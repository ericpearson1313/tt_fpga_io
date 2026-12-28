// vim: ts=4: 
`default_nettype none

// This is a I2C master
// Open drain drivers, sda on io[3], scl on io[2], external pullups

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
	wire sda_in;
	wire sda_oeb;
	wire scl_oeb;

	assign io_out[3] = 0;
	assign io_oeb[3] = sda_oeb;
	assign sda_in    = io_in[3];
	assign io_out[2] = 0;
	assign io_oeb[2] = scl_oeb;

    // Tie off unused I/O outputs
    assign io_oeb[1] = 1;
    assign io_out[1] = 0;
    assign io_oeb[0] = 1;
    assign io_out[0] = 0;

    // Connect up the asic control lines (fpga owns the config of external logic)
    wire dout_we;
    assign port_wadr[7:4] = 4'b0000;    // I2c does not need filtering
    assign port_wadr[3]   = dout_we;    // dout write through we = 1 write a byte
    assign port_wadr[2]   = 0;          // shift_8 enbled up of port_dout[7:0]
    assign port_wadr[1]   = 1;          // Enable pwm0 on port_din[31]
    assign port_wadr[0]   = 1;          // Enable din write strobe on port_din[0]
    assign port_radr[7:0] = 8'h12;      // status outputs (leds)

	// Connect up asic special inputs
	wire baudx2, swap;
	assign baudx2 = port_din[31];// pwm generateing baud x8
	assign swap   = port_din[0]; // spi receive din write strobe

	// Connect up application specific inputs from SPI messages
	wire reset, valid, start, stop;
	wire [7:0] din;
	wire nack;
	assign reset  = port_din[30]; 	// logic reset
	assign din    = port_din[15:8]; // input data
	assign nack   = port_din[16];	
	assign valid  = port_din[1];	// data cycle R/W 8 bits
	assign start  = port_din[2];	// Start Cycle
	assign stop   = port_din[3];	// stop Cycle

	// connect up applicated specific outputs to SPI miso payload

	wire [8:0] dout;
	assign port_dout[31:9] = 0;
	assign port_dout[8:0]  = dout;

    /////////////////
    // Device RTL 
    /////////////////

	// Output regs


	// State machine
	// Idle -2, armed -1, active 0-15, ack 16-17 done 18 (goto idle)
	reg [4:0] state;
	always @(posedge clk)
		state <= ( reset ) ? -2 :
				 ( state == 18 ) ? -2 : 						// immediately goto idle
				 ( state == -2 && swap && valid      || 		// upon new data step from -2 to -1
				   state != -2 && baudx2 ) ? state + 1 : state;	// Step at baud x2

	// SCL output
	reg scl;
	assign scl_oeb = scl;
	always @(posedge clk)
		scl <= 	( reset  ) ? 1 : // scl is hi at reset
				( state == -2 || state == -1 ) ? scl : // hold reg between seq
				( start || stop ) ? 1 : // always set high during start and stop otherwise
				                             state[0] ; // 10 -ve scl pulses 
	// SDA output
	reg sda;
	assign sda_oeb = sda;
	always @(posedge clk)
		sda <= 	( reset ) ? 0 : // sda is hi at reset
				( state == -2 || state == -1 ) ? sda : // hold reg between seq
				( state == 16 || state == 17 ) 	? nack : // send the nack
				( state == 18 ) ? stop : // pull low if not stop in cyc 18
								din[~state[3:1]] ; // always mux out the data MSB first
		
	// Data input shift reg
	reg [7:0] sreg;
	assign dout[8:0] = { sda_in, sreg[7:0] }; // nack in bit 8
	always @(posedge clk)
		sreg <= ( reset  ) ? 0 : 
				( !state[0] ) ? { sreg[6:0], sda_in } : sreg;
	

	// Data write on last cycle
	assign dout_we = ( state == 16 ) ? 1'b1 : 1'b0;

endmodule
`resetall

