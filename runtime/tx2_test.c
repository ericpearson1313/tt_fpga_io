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

int main(int argc, char *argv[])
{
    const char *spi_dev = "/dev/spidev0.0";
    //const char *file_name = "../fabulous/efpga/user_design/micro_uart.bin";
    const char *file_name = "../fabulous/efpga/user_design/micro_xmit2.bin";

    uint8_t mode = SPI_MODE_0;
    uint8_t bits = 8;
    uint32_t speed = 1000000;              // 1 Mhz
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

	// Send cmd = 0x80 to assert FPGAs eventual reset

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

    counter = 625 + (8<<16); // 9600 in baudx8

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

	// Send cmd = 0x80 to de-assert FPGAs reset

	printf("CMD=0x80\n");
    tx5[0] = 0x80;

    counter = 0; // release reset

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

    //
    // Transmit Stdin (CMD-0x80) to talk to fabric user design.
    //

    tx5[0] = 0x80;

	printf("Type Text for transmiossion");
    while (1) {

		// Wait for stdin

		char in_char;

		in_char = getchar();
		
		printf("Char: %c\n", in_char );

		// then write with rx4 = tx_char, and tx5[1] = valid = 1;

			printf("Tx %c\n", in_char);
        	tx5[1] = 0;
        	tx5[2] = 0;
        	tx5[3] = in_char; // char
        	tx5[4] = 2; // valid
        	memset(rx5, 0, sizeof(rx5));
        	if (ioctl(fd, SPI_IOC_MESSAGE(1), &tr5) < 1) {
            	perror("SPI_IOC_MESSAGE");
        	}
    printf("TX:"); for (int i = 0; i < 5; i++) printf(" %02X", tx5[i]);
    printf("    RX:"); for (int i = 0; i < 5; i++) printf(" %02X", rx5[i]); printf("\n");


		// write 0 & read while we see busy =  rx5[1] == 1
		
		int busy;
		busy = 1;
		while( busy ) {
			printf("R");
        	tx5[1] = 0;
        	tx5[2] = 0;
        	tx5[3] = 0;
        	tx5[4] = 0;
        	memset(rx5, 0, sizeof(rx5));
        	if (ioctl(fd, SPI_IOC_MESSAGE(1), &tr5) < 1) {
            	perror("SPI_IOC_MESSAGE");
        	}
    printf("TX:"); for (int i = 0; i < 5; i++) printf(" %02X", tx5[i]);
    printf("    RX:"); for (int i = 0; i < 5; i++) printf(" %02X", rx5[i]); printf("\n");
			busy = rx5[4] & 4;// shoudl be, but hack for now & 2;
			if( busy ) usleep(100000); // slow down polling for now
		}
		printf("Ready seen\n");

		
		printf("Transmit donen");

		// echo

		printf("%c", in_char );
    }
    close(fd);
    return 0;
}
