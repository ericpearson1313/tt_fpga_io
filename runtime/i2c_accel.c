// vim: ts=4: 
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <sys/ioctl.h>

#include <linux/spi/spidev.h>

#define MAX_FILE_SIZE 4096

// I2C port, pin 2 - sda, pin 3 - scl, both signals open drain.
// Reset (din30) puts both sda and scl into high state (un-driven)
// I2C baud rate x4 is provided as input
// SPI commands starts: xmit, revc, start, or stop

int main(int argc, char *argv[])
{
    const char *spi_dev = "/dev/spidev0.0";
    const char *file_name = "../fabulous/efpga/user_design/micro_i2c.bin";

    uint8_t mode = SPI_MODE_0;
    uint8_t bits = 8;
    uint32_t speed = 1000000;              // 1 Mhz

	// 5 byte stancard message buffer
    uint8_t tx5[5];
    uint8_t rx5[5];

	// Read in efpga config file
    if (argc > 1)
        file_name = argv[1];

    uint8_t file_buf[MAX_FILE_SIZE];
    uint8_t tx_buf[MAX_FILE_SIZE + 1];
    uint8_t rx_buf[MAX_FILE_SIZE + 1];

    FILE *fp = fopen(file_name, "rb");
    if (!fp) {
        perror("fopen");
        return 1;
    }

    size_t file_len = fread(file_buf, 1, sizeof(file_buf), fp);
    fclose(fp);

    printf("Read %zu bytes from %s\n", file_len, file_name);

	// Ope Up Spi port

    int fd = open(spi_dev, O_RDWR);
    if (fd < 0) {
        perror("open spidev failed");
        return 1;
    }

    if (ioctl(fd, SPI_IOC_WR_MODE, &mode) < 0) {
        perror("SPI_IOC_WR_MODE");
        return 1;
    }

    if (ioctl(fd, SPI_IOC_WR_BITS_PER_WORD, &bits) < 0) {
        perror("SPI_IOC_WR_BITS_PER_WORD");
        return 1;
    }

    if (ioctl(fd, SPI_IOC_WR_MAX_SPEED_HZ, &speed) < 0) {
        perror("SPI_IOC_WR_MAX_SPEED_HZ");
        return 1;
    }

	// Send cmd = 2 to assert FPGAs eventual reset

	printf("CMD=0x80\n");
    tx5[0] = 0x80;

    uint32_t counter = 1 << 30; // assert FPGA's user design's reset

    tx5[1] = (counter >> 24) & 0xff;
    tx5[2] = (counter >> 16) & 0xff;
    tx5[3] = (counter >>  8) & 0xff;
    tx5[4] = (counter >>  0) & 0xff;

    memset(rx5, 0, sizeof(rx5));

    struct spi_ioc_transfer tr5 = {
       .tx_buf = (unsigned long)tx5,
       .rx_buf = (unsigned long)rx5,
       .len = 5,
       .speed_hz = speed,
       .bits_per_word = bits,
       .delay_usecs = 0,
    };

    if (ioctl(fd, SPI_IOC_MESSAGE(1), &tr5) < 1) {
    	perror("SPI_IOC_MESSAGE");
        return 1;
    }
    printf("TX:"); for (int i = 0; i < 5; i++) printf(" %02X", tx5[i]);
    printf("    RX:"); for (int i = 0; i < 5; i++) printf(" %02X", rx5[i]); printf("\n");


	// Send cmd = 0 to comfigure eFGPA

	printf("CMD=0\n");
    tx_buf[0] = 0x00;                     // configuration-load command
    memcpy(&tx_buf[1], file_buf, file_len);

    size_t tx_len = file_len + 1;

    memset(rx_buf, 0, tx_len);

    struct spi_ioc_transfer tr = {
        .tx_buf = (unsigned long)tx_buf,
        .rx_buf = (unsigned long)rx_buf,
        .len = tx_len,
        .speed_hz = speed,
        .bits_per_word = bits,
        .delay_usecs = 0,
    };

    printf("\nSending %zu-byte configuration transaction...\n", tx_len);

    if (ioctl(fd, SPI_IOC_MESSAGE(1), &tr) < 1) {
        perror("SPI_IOC_MESSAGE");
        return 1;
    }
    printf("TX:"); for (int i = 0; i < tx_len; i++) printf(" %02X", tx_buf[i]); printf("\n");

    printf("Configuration load complete.\n");

	// Send cmd = 1 to comfigure baudx8 for efpga confgs eventaul use

	printf("CMD=1\n");
    tx5[0] = 0x01;

    counter = 15 + (2<<16); // baud 400Khz x 2
    //counter = 60 + (2<<16); // baud 100Khz x 2

    tx5[1] = (counter >> 24) & 0xff;
    tx5[2] = (counter >> 16) & 0xff;
    tx5[3] = (counter >>  8) & 0xff;
    tx5[4] = (counter >>  0) & 0xff;

    memset(rx5, 0, sizeof(rx5));

    if (ioctl(fd, SPI_IOC_MESSAGE(1), &tr5) < 1) {
    	perror("SPI_IOC_MESSAGE");
        return 1;
    } 
    printf("TX:"); for (int i = 0; i < 5; i++) printf(" %02X", tx5[i]);
    printf("    RX:"); for (int i = 0; i < 5; i++) printf(" %02X", rx5[i]); printf("\n");


    // Forever Loop, read & print Accel readings
	// Polling the Accelerometer over I2c
	//   {st}+N, { 7'h15, 1'b0 }+A, { 8'h03 }+A, {sp}+A // write the read address
	//   {st}+N, { 7'h15, 1'b1 }+A,                 // read the data regs
	//           { 8'bzzzzzzzz }+A, { 8'bzzzzxxxx}+A  // read x direcxiton msb fist [11:4], [3:0]
	//           { 8'bzzzzzzzz }+A, { 8'bzzzzxxxx}+A  // read y direcxiton
	//           { 8'bzzzzzzzz }+A, { 8'bzzzzxxxx}+N, {sp}+A  // read z direcxiton, finish with stop
	// 2 is payload, 6 is start, E is stop
	int cmds[13] = { 0x06F0, 0x122A, 0x1203,         0x1E0F,
                     0x06F0, 0x122B, 0x02FF, 0x02FF, 
                                     0x02FF, 0x02FF, 
                                     0x02FF, 0x12FF, 0x1E0F };
	int16_t x, y, z;	// Accellerormeter
    tx5[0] = 0x80;
    tx5[1] = 0;
	printf("MXC4005 Accelerometer Polling\n");
    while (1) {
		for( int cc = 0; cc < 13; cc++ ) { // transmit

			// SPI Command Message
			tx5[2] = ( cmds[cc] >> 12) & 0x01; // nack
        	tx5[3] = ( cmds[cc]      ) & 0xff; // data to transmit
        	tx5[4] = ( cmds[cc] >> 8 ) & 0x0f; // command, 2-data, 4-start, 8-stop
        	memset(rx5, 0, sizeof(rx5)); 
	        if (ioctl(fd, SPI_IOC_MESSAGE(1), &tr5) < 1) { perror("SPI_IOC_MESSAGE"); break; }
        	//printf("TX:"); for (int i = 0; i < 5; i++) printf(" %02X", tx5[i]);
        	//printf("    RX:"); for (int i = 0; i < 5; i++) printf(" %02X", rx5[i]);
			//printf("\n");

			// Now poll until we see a byte returned
			while( rx5[0] == 0 ) { 
				tx5[4] &= 0x0C; // no valid , but hold data & controls constant
        		memset(rx5, 0, sizeof(rx5)); 
	        	if (ioctl(fd, SPI_IOC_MESSAGE(1), &tr5) < 1) { perror("SPI_IOC_MESSAGE"); break; }
        		//printf("TX:"); for (int i = 0; i < 5; i++) printf(" %02X", tx5[i]);
        		//printf("    RX:"); for (int i = 0; i < 5; i++) printf(" %02X", rx5[i]);
				//printf("\n");
			}
        //usleep(1000);   // 100 ms, remove/change as desired

			// Stash the accellerometer data
			switch( cc ) {
				case 6: x =  rx5[4]<<8 ; break;
				case 7: x |= rx5[4]; x >>= 4;break;
				case 8: y =  rx5[4]<<8 ; break;
				case 9: y |= rx5[4]; y >>= 4;; break;
				case 10:z =  rx5[4]<<8 ; break;
				case 11:z |= rx5[4]; z >>= 4; break;
				default: break;
			}
		}


		printf("X,Y,Z = { %d, %d, %d }\n", x, y, z);
        fflush(stdout);
        usleep(100000);   // 100 ms, remove/change as desired
    }

    close(fd);
    return 0;
}
