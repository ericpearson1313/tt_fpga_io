// vim: ts=4: 
`default_nettype none

module micro_uart(
    input wire clk,
    input wire [3:0] io_in,
    output wire [3:0] io_out,
    output wire [3:0] io_oeb
	);

	// Connect up eFPGA's real I/O
    wire rx; // rs232 rx input
    wire tx;
    assign rx = io_in[0];
    assign io_out = { 2'b00, tx, 1'b0 }; // output tx 
    assign io_oeb = { 4'b1001 }; // output disable Rx

	wire [31:0] port_dout;
	wire [31:0] port_din;


	(* keep *) bram #(
        .LOC(0)
	) ram0 (
        .clk(clk),
        .waddr(8'hAB),
        .raddr(8'hCD),
        .cfg  (8'b00010000),
        .wdata(port_dout),
        .rdata(port_din)
	);

	// asic inputs
	wire baudx8, reset, valid, swap;
	assign baudx8 = port_din[31];
	assign reset  = port_din[30];
	assign valid  = port_din[1];
	assign swap   = port_din[0];


	// asic Outputs
	reg busy;
	assign port_dout[31:2] = 0;
	assign port_dout[1]    = busy;
	assign port_dout[0]    = 1; // WE for write thru


	always @(posedge clk)
    	busy <= ( reset ) ? 1'b0 :
             	( swap && valid ) ? 1'b1 :	
             	( baudx8 && count[6:5] == 2'b10 ) ? 1'b0 : busy;

	reg [6:0] count;
	always @(posedge clk)
		count <= ( reset ) ? -17 : 
				 ( !busy ) ? -17 :
				 ( baudx8 ) ? count + 1 : count;

	reg [7:0] sreg;
	always @(posedge clk)
    	sreg <= ( reset) ? 0 :
			     ( swap && valid ) ? port_din[15:8] : sreg;
             	 //( baudx8 && !count[6] && count[2:0] == 3'b111 ) ? { 1'b0, sreg[7:1] } : sreg;

	//always @(posedge clk)
    assign	tx = 	( count[6:3] == 4'b1111 ) ? 1'b0 : // start bit
          		( !count[6] ) ? sreg[~count[2:0]] : 1'b1;
	
endmodule

`resetall
