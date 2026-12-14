import click
from reader import click_odb

@click.command()
@click_odb
def cli(reader):
    print("=== HELLO FROM PRE-GLOBAL PLACEMENT HOOK ===")
    block = reader.block

    matched_nets = []
    matched_pins = []
    matched_cells = []

    for net in block.getNets():
        net_name = net.getName()
        if "LUT_flop" in net_name:
            matched_nets.append(net_name)
            for iterm in net.getITerms():
                if iterm.isOutputSignal():
                    matched_pins.append(iterm)
                    matched_cells.append(iterm.getInst().getName())

    print(f"Matched nets count : {len(matched_nets)}")
    for n in matched_nets[:10]:
        print(f"  Sample net: {n}")

    print(f"Matched Pin counts : {len(matched_pins)}")
    print(f"Matched Cell counts : {len(matched_cells)}")
    for c in matched_cells[:10]:
        print(f"  Sample cell: {c}")

    print("=== END PRE-GLOBAL PLACEMENT HOOK ===")

if __name__ == "__main__":
    cli()

