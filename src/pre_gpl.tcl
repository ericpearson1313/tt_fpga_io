puts "=== HELLO FROM PRE-GLOBAL PLACEMENT HOOK ==="
 
# Load standard-cell Liberty models and link the OpenSTA network so get_nets/get_pins work
read_liberty [lindex $::env(LIB_SYNTH) 0]
link_design $::env(DESIGN_NAME)

# Only the net names surive the flow and flatenning
# LUT_flop will find 8 nets per FAB Tile the outptu of the 8 flops driving them

# Nets
set matched_nets [get_nets *LUT_flop*]
puts "Matched nets count : [llength $matched_nets]"
foreach n [lrange $matched_nets 0 9 ] {
    puts "  Sample net: [get_name $n]"
}

# Pins driving the net 
set matched_pins [get_pins -of_objects $matched_nets -filter "direction==output"]
puts "Matched Pin counts : [llength $matched_pins]"

# Cells with those piont
set matched_cells [get_cells -of_objects $matched_pins]
puts "Matched Cell counts : [llength $matched_cells]"


puts "=== END PRE-GLOBAL PLACEMENT HOOK ==="
