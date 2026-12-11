#
# lookup_coords.awk
#
# usage:
# awk -f lookup_coords.awk flops.csv tt_um_fpga_io.def > flop_coords.csv
#

# First file: net,instance
FNR==NR {
    split($0,f,",")
    net[f[2]] = f[1]     # instance -> net
    next
}

# DEF placement lines
/^ *-/ {
    inst = $2

    if (!(inst in net))
        next

    if (match($0, /\( *([0-9]+) +([0-9]+) *\)/, m)) {
        x = m[1]
        y = m[2]

        print net[inst] "," inst "," x "," y
    }
}
