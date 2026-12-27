// vim: ts=4: 
/*
 * Copyright (c) 2024 Your Name
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_fpga_io(
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
`ifdef __ALTERA_STD__
	 output wire [31:0] fpga_probe,
	 output wire [3:0]  spi_probe,
`endif
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  	// All output pins must be assigned. If not used, assign to 0.
  	//assign uo_out[7:3]  = ui_in + uio_in;  // Example: ou_out is the sum of ui_in and uio_in
	//assign uio_out[7:4] = 0;
	//assign uio_oe[7:4] = 0;

  	// List all unused inputs to prevent warnings
  	wire _unused = &{ena, clk, rst_n, uio_in[7], ui_in[7:1], 1'b0};

	//////////////////////////////////////////////////
	//
  	// Integrate the eFGPA (or EMUlaed user code)
	//
	//////////////////////////////////////////////////


	// Output Bits connect
	wire [7:0] efpga_radr, efpga_wadr;
	wire config_led;
	assign uo_out[7:0] = { efpga_radr[7:1], efpga_radr[0] ^ config_led };
	
  	//Config related ports on fpga
	wire config_rst_n;
  	wire config_strobe;
  	wire [31:0] config_data;

	// The spi port
	wire spi_clk;
	wire spi_ncs;
	wire spi_mosi;
	wire spi_miso;
	wire ss_spi; // if 1 spi_clk = clk 
	assign ss_spi  = ui_in[0];
	assign spi_clk = uio_in[4];
	assign spi_ncs = uio_in[5];
	assign spi_mosi= uio_in[6];
	assign uio_out[7] = spi_miso;
	assign uio_out[6:4] = 3'b000;
	assign uio_oe[7]  = !spi_ncs; // active low spi cs

	// invert iob for FAB -> TT
	wire [3:0] uio_oeb;
	assign uio_oe[3:0] = ~uio_oeb[3:0];
	assign uio_oe[6:4] = 3'b000; // spi inputs

    // efpga fabric's user_design's data port
   	wire [31:0] efpga_din, efpga_dout;

	// Efpga uio port
	wire [3:0] efpga_uio_in;
	wire [3:0] efpga_uio_out;
	wire [3:0] efpga_uio_oeb;

//`define EMU_UART
`ifdef EMU_UART
  	micro_uart i_uart (
    	.clk(clk),
    	.io_in(  efpga_uio_in[3:0] ),
    	.io_out( efpga_uio_out[3:0] ),
    	.io_oeb( efpga_uio_oeb[3:0] ),
		// emulation only I/O
        //.reset    ( !rst_n ),
        .port_din(  efpga_din ),
    	.port_dout( efpga_dout )
	);
	assign efpga_radr = 8'h00;
	assign efpga_wadr = 8'h00;
`else // eFPGA
    wire [1:0] xs_uio_out, xs_uio_in, xs_uio_oeb;
    assign xs_uio_in = 0;
  	my_eFPGA_top i_efpga (
        //External IO port (dunno what this means)
        .A_config_C		( ),
        .B_config_C		( ),
        .Config_accessC ( ),
		// Actual I/O ports from the fabric
		.I_top                 ( { xs_uio_out, efpga_uio_out[3:0]} ),
		.O_top                 ( { xs_uio_in,  efpga_uio_in[3:0]}  ),
		.T_top                 ( { xs_uio_oeb, efpga_uio_oeb[3:0]} ),
        // System
        .CLK			( clk ),
        .resetn			( config_rst_n ), // reset before config
		// Parallel config (Use this)
        .SelfWriteStrobe( config_strobe ),
        .SelfWriteData	( config_data ),
		// Rs232 config n/a
        .Rx				( 1'b0 ),
        .ComActive		( ),
        .ReceiveLED		( ),
		// bitbang n/a
        .s_clk			( 1'b0 ),
        .s_data			( 1'b0 ),
		// Backdoor
    	.bd0_din(  efpga_din  ),
    	.bd0_dout( efpga_dout ),
    	.bd0_radr( efpga_radr ),
    	.bd0_wadr( efpga_wadr )
	);
`endif // EMU

	
	//////////////////////////////////////////////////
	// Efpga I/O filters, selectable
	//////////////////////////////////////////////////

	// Register FPGA controls
	reg [7:4] efpga_wadr_q;
	always @(posedge clk)
		efpga_wadr_q[7:4] <= ( !rst_n ) ? 0 : efpga_wadr[7:4];
	// UIO_in Input filters
	reg [3:0] cc0, cc1, cc2, cc3;
	reg [3:0] uio_in_filt;
	always @(posedge clk) begin
		cc0 <= uio_in[3:0];
		cc1 <= cc0;
		cc2 <= cc1;
		cc3 <= cc2;
		uio_in_filt[0] <= (!rst_n) ? 0 : (cc1[0]&cc2[0]&cc3[0]) ? 1 : (!cc1[0]&!cc2[0]&!cc3[0]) ? 0 : uio_in_filt[0];
		uio_in_filt[1] <= (!rst_n) ? 0 : (cc1[1]&cc2[1]&cc3[1]) ? 1 : (!cc1[1]&!cc2[1]&!cc3[1]) ? 0 : uio_in_filt[1];
		uio_in_filt[2] <= (!rst_n) ? 0 : (cc1[2]&cc2[2]&cc3[2]) ? 1 : (!cc1[2]&!cc2[2]&!cc3[2]) ? 0 : uio_in_filt[2];
		uio_in_filt[3] <= (!rst_n) ? 0 : (cc1[3]&cc2[3]&cc3[3]) ? 1 : (!cc1[3]&!cc2[3]&!cc3[3]) ? 0 : uio_in_filt[3];
	end
	
	// UIO_out, oeb output registers
	reg [3:0] uio_out_reg, uio_oeb_reg;
	always @(posedge clk) begin
		uio_out_reg <= ( !rst_n ) ? 0 : efpga_uio_out;
		uio_oeb_reg <= ( !rst_n ) ? 0 : efpga_uio_oeb;
	end

	// FPGA controlled filter based on efpga_wadr[7:4]
	assign uio_out[3] 		= ( efpga_wadr_q[7] ) ? uio_out_reg[3] : efpga_uio_out[3];
	assign uio_out[2] 		= ( efpga_wadr_q[6] ) ? uio_out_reg[2] : efpga_uio_out[2];
	assign uio_out[1] 		= ( efpga_wadr_q[5] ) ? uio_out_reg[1] : efpga_uio_out[1];
	assign uio_out[0] 		= ( efpga_wadr_q[4] ) ? uio_out_reg[0] : efpga_uio_out[0];
	assign uio_oeb[3] 		= ( efpga_wadr_q[7] ) ? uio_oeb_reg[3] : efpga_uio_oeb[3];
	assign uio_oeb[2] 		= ( efpga_wadr_q[6] ) ? uio_oeb_reg[2] : efpga_uio_oeb[2];
	assign uio_oeb[1] 		= ( efpga_wadr_q[5] ) ? uio_oeb_reg[1] : efpga_uio_oeb[1];
	assign uio_oeb[0] 		= ( efpga_wadr_q[4] ) ? uio_oeb_reg[0] : efpga_uio_oeb[0];
	assign efpga_uio_in[3] 	= ( efpga_wadr_q[7] ) ? uio_in_filt[3] :        uio_in[3];
	assign efpga_uio_in[2] 	= ( efpga_wadr_q[6] ) ? uio_in_filt[2] :        uio_in[2];
	assign efpga_uio_in[1] 	= ( efpga_wadr_q[5] ) ? uio_in_filt[1] :        uio_in[1];
	assign efpga_uio_in[0] 	= ( efpga_wadr_q[4] ) ? uio_in_filt[0] :        uio_in[0];

	//////////////////////////////////////////////////
	//
	// SPI Slave Interface
	//
	//////////////////////////////////////////////////

	// Metastable spi inputs
	reg [8:0] spi_cc;
	always @(posedge clk) 
		spi_cc <= ( !rst_n ) ? 0 : { spi_cc[5:0], spi_clk, spi_ncs, spi_mosi };

	// glitch filter SPI Inputs
	reg pfilt_clk, pfilt_ncs, pfilt_mosi;
	always @(posedge clk) begin
		pfilt_clk <= ( !rst_n ) ? 0 : ( spi_cc[8] && spi_cc[5] ) ? 1 : ( !spi_cc[8] && !spi_cc[5] ) ? 0 : pfilt_clk;
		pfilt_ncs <= ( !rst_n ) ? 0 : ( spi_cc[7] && spi_cc[4] ) ? 1 : ( !spi_cc[7] && !spi_cc[4] ) ? 0 : pfilt_ncs;
		pfilt_mosi<= ( !rst_n ) ? 0 : ( spi_cc[6] && spi_cc[3] ) ? 1 : ( !spi_cc[6] && !spi_cc[3] ) ? 0 : pfilt_mosi;
	end

	// detect rising, spi clk edges, or always asserte if ss_spi = 1;
	reg pclk_rise; // data sampled on rise and launched on fall
	always @(posedge clk) begin
		pclk_rise <= ( !rst_n ) ? 0 : ( !pfilt_clk &&  spi_cc[8] &&  spi_cc[5] ) ? 1 : 0;
	end

	// Bypass spi input filtering when source synchronous
	wire filt_clk, filt_ncs, filt_mosi, clk_rise;
	assign filt_clk = ( ss_spi ) ? 1'b0 : pfilt_clk;
	assign filt_ncs = ( ss_spi ) ? spi_ncs : pfilt_ncs;
	assign filt_mosi= ( ss_spi ) ? spi_mosi : pfilt_mosi;
	assign clk_rise = ( ss_spi ) ? 1'b1 : pclk_rise;

	// Bit counter count active bits
	reg [15:0] spi_bitcount;
	always @(posedge clk)
		spi_bitcount <= ( !rst_n ) ? 0 : ( filt_ncs ) ? 0 : ( clk_rise ) ? spi_bitcount + 1 : spi_bitcount;
	

	// First byte is CMD (msb first)
	reg [7:0] cmd_data;
	always @(posedge clk)
		cmd_data <= ( !rst_n ) ? 0 : ( clk_rise && !filt_ncs && spi_bitcount <= 7 ) ? { cmd_data[6:0], filt_mosi } : cmd_data;
	reg byte_strobe;
	always @(posedge clk)
		byte_strobe <= ( clk_rise && !filt_ncs && spi_bitcount[2:0]  == 7 ) ? 1'b1 : 1'b0;

	
	// turn on config led when loading fpga bitstream
	assign config_led = ( !filt_ncs && cmd_data == 8'b0 && spi_bitcount > 7 ) ? 1'b1 : 1'b0;

	// shift in data upon ncs, and count bits

    // maintain 32 bit input register
	reg [31:0] spi_ireg;
	always @(posedge clk)
		spi_ireg <= ( !rst_n ) ? 0 : ( clk_rise && !filt_ncs && spi_bitcount > 7 ) ? { spi_ireg[30:0], filt_mosi } : spi_ireg;
	wire [31:0] wdata;
	assign wdata = spi_ireg;

	// generate strobe:
	// we_pwm after 5th bute received, where cmd == 1
	// we_fabric after last bit of 5th bute received, where cmd == 2
	// re_fabric before first bit of 2nd byte (ready to shift out) where cmd == 2
    // we_config immediately after last bit of 5th, and 5th+N*4th 
	wire we_config; // write a config word
	wire rst_config; // Reset teh config
	wire we_pwm; // laod data into ratio pwm
	wire we_fabric; // load fabric data iin reg
	wire re_fabric; // fabic data out rA eg will be registered based on en=rd
	
	assign we_config 	= ( byte_strobe && cmd_data == 8'h00 && spi_bitcount >= 40 && spi_bitcount[4:0] == 8) ? 1'b1 : 1'b0;
	assign rst_config	= ( cmd_data == 8'h00 && spi_bitcount >=  8 && spi_bitcount < 16) ? 1'b1 : 1'b0;
	assign we_pwm 		= ( byte_strobe && cmd_data == 8'h01 && spi_bitcount == 40 ) ? 1'b1 : 1'b0;
	assign we_fabric 	= ( byte_strobe && cmd_data == 8'h80 && spi_bitcount == 40 ) ? 1'b1 : 1'b0;
	assign re_fabric    = ( ss_spi && clk_rise && !filt_ncs && cmd_data[4:0]  == 5'b10000 && spi_bitcount == 5 ||
                           !ss_spi && clk_rise && !filt_ncs && cmd_data[3:0]  == 4'b1000  && spi_bitcount == 4 ) ? 1'b1 : 1'b0;

`ifdef __ALTERA_STD__
	assign spi_probe = { clk_rise, filt_mosi, cmd_data == 8'h01, filt_clk };
`endif

	//////////////////////////////////////////////////
	// eFPGA config interface
	//////////////////////////////////////////////////
	reg [31:0] config_reg;
	always @(posedge clk) 
		config_reg <= ( !rst_n ) ? 0 : ( we_config ) ? wdata : config_reg;
	assign config_data = config_reg; 
	reg [3:0] cyc_cnt;
	reg cyc_stb;
	always @(posedge clk) 
		cyc_cnt <= ( !rst_n ) ? 0 : ( we_config ) ? 1 : ( cyc_cnt != 0 ) ? cyc_cnt + 1 : cyc_cnt; // 16 cycle seqence
	always @(posedge clk) 
		cyc_stb <= ( cyc_cnt == 4'd8 ) ? 1'b1 : 1'b0;
	assign config_strobe = cyc_stb;

	reg cyc_rst_n;
	always @(posedge clk) 
		cyc_rst_n <= ( !rst_n || rst_config ) ? 1'b0 : 1'b1; // reset before config
	assign config_rst_n = cyc_rst_n;
		
	//////////////////////////////////////////////////
	// Itegrate a ratio pwm writable register
	//////////////////////////////////////////////////

	wire pwm;
	reg [15:0] num, den;
	always @(posedge clk)
		{ num, den } <= ( !rst_n ) ? { 16'd0, 16'd1 } : ( we_pwm ) ? wdata : { num, den };
	recip_pwm #( 16 ) i_pwm0 ( clk, !rst_n, num, den, pwm );
`ifdef __ALTERA_STD__
	assign fpga_probe = { num, den };
`endif

	//////////////////////////////////////////////////
	// Efabric input and outptu regs and mailcox.
	//////////////////////////////////////////////////

	reg [31:0] efpga_din_reg;
	reg [31:0] efpga_dout_reg;
	always @(posedge clk) begin
		// 32 bit register into efabric
		efpga_din_reg[0]     <= ( !rst_n ) ? 0 : ( efpga_wadr[0] ) ? we_fabric : // sel din[0] = write strobe
                                                      ( we_fabric ) ? wdata[0] : // else from spi mosi payload
                                                              efpga_din_reg[0] ; // else hold
		efpga_din_reg[30:1]  <= ( !rst_n ) ? 0 : ( we_fabric     ) ? wdata[30:1] : efpga_din_reg[30:1];	// load form spi mosi payload
	    efpga_din_reg[31]    <= ( !rst_n ) ? 0 : ( efpga_wadr[1] ) ? pwm :
                                                 ( we_fabric     ) ? wdata[31] : efpga_din_reg[31] ;
		// 32 bit register out of efabric
		efpga_dout_reg[31:0] <= ( !rst_n ) ? 0 : ( efpga_wadr[3:2] == 2'b10 ) ? efpga_dout[31:0] :  // 32b write
                        ( efpga_wadr[3:2] == 2'b11 ) ? { efpga_dout_reg[23:0], efpga_dout[7:0] } :  // shift in 8b
				  														    efpga_dout_reg[31:0] ;  // else hold
	end
	assign efpga_din[31:0] = efpga_din_reg[31:0];

	// Mailbox counter: inc on fabric writes (efpga_wadr[3]=1) clip 7, cleared by spi re_fabric
	reg [2:0] mailcnt; // counter of fabric words writes sample with the payload data for spi miso payload.
	// The mailcnt will captured with re_fabric along with the payload.
	// Concurrent reads and writes to the fabric do not have data collision, but mailcnt is set to 1.
	always @(posedge clk) 
		mailcnt <= ( !rst_n ) ? 0 : 
					( efpga_wadr[3] && re_fabric ) ? 1 :
					( re_fabric ) ? 0 :
					( efpga_wadr[3] && mailcnt != 7 ) ? mailcnt + 1 : mailcnt;

	// Connect up a 32+3 bit output register
	reg [31+3:0] spi_oreg;
	always @(posedge clk)
		spi_oreg <= ( !rst_n ) ? 0 : ( re_fabric ) ? { mailcnt, efpga_dout_reg } : 
                                     ( clk_rise && !filt_ncs ) ? { spi_oreg[30+3:0], 1'b0 } : spi_oreg;
	// Spi output
	assign spi_miso = spi_oreg[31+3];

endmodule
