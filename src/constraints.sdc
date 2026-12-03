create_clock -name clk -period 20.000 [get_ports clk]
set_input_delay 10.000 -clock clk [remove_from_collection [all_inputs] [get_ports clk]]
set_output_delay 10.000  -clock clk [all_outputs]
set_false_path -through [get_pins i_efpga/*]
