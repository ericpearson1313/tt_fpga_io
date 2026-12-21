// vim: ts=4: 
`default_nettype none

//`define EMU_UART

module micro_uart (
    input wire clk,
    input wire [3:0] io_in,
    output wire [3:0] io_out,
    output wire [3:0] io_oeb
`ifdef EMU_UART
    ,input wire [31:0] port_din,
	output wire [31:0] port_dout,
	output wire [7:0] port_wadr,
	output wire [7:0] port_radr
`endif
`ifdef __ALTERA_STD__
    ,input wire [31:0] port_din,
	output wire [31:0] port_dout,
	output wire [7:0] port_wadr,
	output wire [7:0] port_radr
`endif
	);

`ifndef __ALTERA_STD__
`ifndef EMU_UART 

	//
	// The BRAM is our conestion to the ASIC in the efabric
    // but wires are needed for fpga.
    //

	wire [31:0] port_dout;  // efgpa output wires
	wire [31:0] port_din;   // efgpa input wires
	wire [7:0] port_wadr;
	wire [7:0] port_radr;

	(* keep *) bram #(
    	    .LOC(0)
	) i_notreallyram (
    	    .clk(clk),
    	    .waddr( port_wadr ),
    	    .raddr( port_radr ),
    	    .cfg  ( 8'b00010000), // no ram registers
    	    .wdata( port_dout ),
    	    .rdata( port_din  )
	);
`endif
`endif

	// Connect up eFPGA's real I/O
    wire rx; // rs232 rx input io0 input
	wire tx; // rs232 tx output io1 output
	assign io_oeb[0] = 1; // IO0 is input
    assign rx = io_in[0]; // Rx from IO0
	assign io_oeb[1] = 0; // IO1 is output
	assign io_out[1] = tx; // Tx drives IO1
	assign tx = rx; // rs232 looback

	// Tie off unused I/O outputs
	assign io_oeb[3:2] = 2'b11; // disable drive
	assign io_out[0] = 0;
	assign io_out[3:2] = 0;

	// Connect up the asic control lines (fpga owns the config of external logic)
	wire dout_we;
	assign port_wadr[7:4] = 4'b0001; 	// enable signal coniditioning for I/O port 0
	assign port_wadr[3]   = dout_we; 	// port dout write strobe
	assign port_wadr[2]   = 1; 			// shift_8 enbled up of port_dout[7:0]
	assign port_wadr[1]   = 1; 			// Enable pwm0 on port_din[31]
	assign port_wadr[0]   = 0; 			// Enable din write strobe on port_din[0]
	assign port_radr[7:0] = 8'hED; 		// status outputs (leds)

	// Connect up asic special support singnals
	reg baudx8;
    always @(posedge clk) 
		baudx8 <= port_din[31]; // pwm output widely distributed in logic

   	// Connect up application specific inputs from SPI messages
	wire reset; // use a spi payload message bit 30 as a reset.
	assign reset = port_din[30];

    // connect up applicated specific outputs to SPI miso payload
	wire [7:0] dout;
	assign port_dout[31:8] = 24'hABCDEF;
	assign port_dout[7:0] = dout[7:0];

	/////////////////
	// Device RTL 
	/////////////////

	// input sampling and falling edge det
    reg rxf;
    always @(posedge clk) 
		rxf <= ( reset ) ? 1'b1 : ( baudx8 ) ? rx : rxf;
    wire fall;
	assign fall = rxf & !rx & baudx8;

    // counter
    reg [6:0] count; // from -13 to 56, with sampels at 0, 8, ... 56.
	// if -13 don't count until fall, else count until 56 teh -13
    always @(posedge clk)
		count <= 	( reset ) ? -13 : 
				    ( count[6:2] == 5'b11100 && !fall || !baudx8         ) ? count 	  :
					( count[6:2] == 5'b11100 &&  fall || count[6:3] != 7 ) ? count+1  : -13;

    // sample at 0, 8, 16, ... 56
	wire sample;
    assign sample = ( baudx8 && !count[6] && count[2:0] == 0 ) ? 1'b1 : 1'b0;

	// generated write strobe at 56 coincident with last sample
	assign dout_we = ( baudx8 && count[6:3] == 7 ) ? 1'b1 : 1'b0;

    // Uart Data reg
    reg [7:0] data_reg;
    always @(posedge clk) 
		data_reg <= ( reset ) ? 0 : ( sample ) ? { rxf, data_reg[7:1] } : data_reg;

	// Connect up the data output port, last bit and shifted prev 7 bits.
	assign dout[7:0] = { rxf, data_reg[7:1] };

endmodule
`resetall
