// vim: ts=4: 
`default_nettype none

// This is a Rs232 transmitter

module micro_uart (
    input wire clk,
    input wire [3:0] io_in,
    output wire [3:0] io_out,
    output wire [3:0] io_oeb
    );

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

    // Connect up eFPGA's real I/O
    wire rx; // rs232 rx input io0 input
    wire tx; // rs232 tx output io1 output
    assign io_oeb[0] = 1; // IO0 is input
    assign rx = io_in[0]; // Rx from IO0
    assign io_oeb[0] = 0; // IO1 is output
    assign io_out[1] = tx; // Tx drives IO1

    // Tie off unused I/O outputs
    assign io_oeb[3:2] = 2'b11; // disable drive
    assign io_out[0]   = 0;
    assign io_out[3:2] = 0;

    // Connect up the asic control lines (fpga owns the config of external logic)
    wire dout_we;
    assign port_wadr[7:4] = 4'b0001;    // enable signal coniditioning for I/O port 0
    assign port_wadr[3]   = 1;    		// dout write through we = 1;
    assign port_wadr[2]   = 0;          // shift_8 enbled up of port_dout[7:0]
    assign port_wadr[1]   = 1;          // Enable pwm0 on port_din[31]
    assign port_wadr[0]   = 1;          // Enable din write strobe on port_din[0]
    assign port_radr[7:0] = 8'hEC;      // status outputs (leds)

	// Connect up asic special inputs
	wire baudx8, swap;
	assign baudx8 = port_din[31];// pwm generateing baud x8
	assign swap   = port_din[0]; // spi receive din write strobe

	// Connect up application specific inputs from SPI messages
	wire reset, valid;
	wire [7:0] din;
	assign reset  = port_din[30]; 	// logic reset
	assign valid  = port_din[1]; 	// valid data flag
	assign din    = port_din[15:8]; // input data

	// connect up applicated specific outputs to SPI miso payload
	reg busy;
	assign port_dout[31:2] = 0;
	assign port_dout[1]    = busy;
	assign port_dout[0]    = 0; 

    /////////////////
    // Device RTL 
    /////////////////

	always @(posedge clk)
    	busy <=  ( reset ) ? 1'b0 :
             	 ( swap && valid ) ? 1'b1 :	
             	 ( baudx8 && count[6:5] == 2'b10 ) ? 1'b0 : busy;

	reg [6:0] count;
	always @(posedge clk)
		count <= ( reset ) ? -17 : 
				 ( !busy ) ? -17 :
				 ( baudx8 ) ? count + 1 : count;

	reg [7:0] sreg;
	always @(posedge clk)
    	sreg <=  ( reset) ? 0 :
			     ( swap && valid ) ? din : sreg;

    assign	tx = ( count[6:3] == 4'b1111 ) ? 1'b0 : // start bit
          		 ( !count[6] ) ? sreg[count[5:3]] : 1'b1;
	
endmodule
`resetall
