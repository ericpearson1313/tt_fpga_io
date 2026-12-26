// vim: ts=4: 
`default_nettype none

// This is a SPI master
// Drives spi_clk, spi_ncs, and spi_mosi
// Samples spi_miso.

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
	wire spi_clk;
	wire spi_ncs;
	wire spi_miso;
	wire spi_mosi;

    assign io_oeb[0] = 0;
    assign io_out[0] = spi_clk;
    assign io_oeb[1] = 0;
    assign io_out[1] = spi_ncs;
    assign io_oeb[2] = 0;
    assign io_out[2] = spi_miso;
    assign io_oeb[3] = 1;
    assign io_out[3] = 0;
	assign spi_miso  = io_in[3];

    // Connect up the asic control lines (fpga owns the config of external logic)
    wire dout_we;
    assign port_wadr[7:4] = 4'b0000;    // Filtering interfere's with speed, but can be used for slow SPI
    assign port_wadr[3]   = dout_we;    // dout write through we = 1 write a byte
    assign port_wadr[2]   = 1;          // shift_8 enbled up of port_dout[7:0]
    assign port_wadr[1]   = 1;          // Enable pwm0 on port_din[31]
    assign port_wadr[0]   = 1;          // Enable din write strobe on port_din[0]
    assign port_radr[7:0] = 8'h33;      // status outputs (leds)

	// Connect up asic special inputs
	wire baudx4, swap;
	assign baudx4 = port_din[31];// pwm generateing baud x8
	assign swap   = port_din[0]; // spi receive din write strobe

	// Connect up application specific inputs from SPI messages
	wire reset, valid, start, stop;
	wire [7:0] din;
	assign reset  = port_din[30]; 	// logic reset
	assign din    = port_din[15:8]; // input data
	assign valid  = port_din[1];	// data cycle R/W 8 bits
	assign start  = port_din[2];	// Start Cycle
	assign stop   = port_din[4];	// stop Cycle

	// connect up applicated specific outputs to SPI miso payload

	wire [7:0] dout;
	assign port_dout[31:8] = 0;
	assign port_dout[7:0]  = dout;

    /////////////////
    // Device RTL 
    /////////////////

	// State machine
	// Idle -2, armed -1, active 0-31, done 32 (goto idle)
	reg [5:0] state;
	always @(posedge clk)
		state <= ( reset ) ? -2 :
				 ( state[5] &&!state[4] ) ? -2 : // Done goto idle
				 ( state[5] && state[1] && !state[0] && baudx4 || 	// step from -1 
				   state[5] && state[0] && swap && valid       || 	// step from -2 to -1
				  !state[5] && baudx4 ) ? state + 1 : state;   		// Step at baud x4

	// SCLK output
	reg sclk;
	assign spi_clk = sclk;
	always @(posedge clk)
		sclk <=	( reset  ) ? 0 : // sclk is 0 at reset
				( state[5] ) ? 0 : // unclocked between seq
				( start ) ? 0 : // start interval is unclocked
				( stop  ) ? 0 : // stop  interval is unclocked
				           (state[1]^state[0]) ; // 8 positive clk pulses 

	// NCS output
	reg ncs;
	assign spi_ncs = ncs;
	always @(posedge clk)
		ncs <=	( reset  ) ? 1 : // ncs is hi at reset
				( state[5] ) ? ncs: // hold reg between seq
				( start ) ? 0 : // start interval 1 -> 0;
				( stop  ) ? 1 : // stop  interval 0 -> 1;
				            0 ; // Low during data transfers

	// MOSI output
	reg mosi;
	assign spi_mosi = mosi;
	always @(posedge clk)
		mosi <= ( reset ) ? 0 : // data is low at reset
				( state[5] ) ? 0 : // between seqences data is don't care
				( start ) ? 0 : // start interval is don't care
				( stop  ) ? 0 : // stop  interval is don't care
			    		din[~state[4:2]]; // always mux out the data 

	// Data input shift reg
	reg [6:0] sreg;
	assign dout[7:0] = { sreg[6:0], spi_miso };
	always @(posedge clk)
		sreg <= 	//( reset  ) ? 0 : 
					( state[1:0] == 2'b01 ) ? { sreg[5:0], spi_miso } : sreg;
	

	// Data write on last cycle
	assign dout_we = ( state[5:4] == 2'b10 ) ? 1'b1 : 1'b0;

endmodule
`resetall

