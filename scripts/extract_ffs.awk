#
# extract_ffs.awk
#
# output:
# net_name,ff_instance
#
# usage:
# awk -f extract_ffs.awk tt_um_fpga_io.nl.v > flops.csv
 
# Remember current FF instance
/^ *sg13cmos5l_dfrbpq_1 / {
    inst = $2
    next
}
 
# Look for Q connections
/\.Q\(/ {
 
    net = $0
 
    sub(/^.*\.Q\(/, "", net)
    sub(/\).*/, "", net)
 
    gsub(/^[ \t]+/, "", net)
    gsub(/[ \t]+$/, "", net)
 
    # Only the FPGA config flops
    if (net ~ /\.LUT_flop$/) {
        print net "," inst
    }
}
