puts "=== HELLO FROM PRE-GLOBAL PLACEMENT HOOK ==="

# Load LibreLane-generated environment variables (_env.tcl) if present in step directory
if {[file exists _env.tcl]} {
    source _env.tcl
}

# Load the incoming OpenDB database from the previous step
read_db $::env(CURRENT_ODB)

# Only the net names surive the flow and flatenning
# LUT_flop will find 8 nets per FAB Tile the outptu of the 8 flops driving them

# Access the already-loaded OpenDB design block (no read_liberty or link_design needed)
set block [ord::get_db_block]

set matched_nets {}
set matched_pins {}
set matched_cells {}

# Nets -> Pins driving the net -> Cells with those pins
foreach net [$block getNets] {
    set net_name [$net getName]
    if {[string match "*LUT_flop*" $net_name]} {
        lappend matched_nets $net_name
        foreach iterm [$net getITerms] {
            if {[$iterm isOutputSignal]} {
                lappend matched_pins $iterm
                lappend matched_cells [[$iterm getInst] getName]
            }
        }
    }
}

# Report Nets
puts "Matched nets count : [llength $matched_nets]"
foreach n [lrange $matched_nets 0 9] {
    puts "  Sample net: $n"
}

# Report Pins driving the net
puts "Matched Pin counts : [llength $matched_pins]"

# Report Cells with those pins
puts "Matched Cell counts : [llength $matched_cells]"
foreach c [lrange $matched_cells 0 9] {
    puts "  Sample cell: $c"
}

# Save the OpenDB database for GlobalPlacement
write_db $::env(SAVE_ODB)

puts "=== END PRE-GLOBAL PLACEMENT HOOK ==="
