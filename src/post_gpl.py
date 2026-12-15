import click
from reader import click_odb

@click.command()
@click_odb
def cli(reader):
    block = reader.block
    n = 0
    for inst in block.getInsts():
        if inst.getMaster().isBlock():
            continue
        if inst.getPlacementStatus() == "FIRM":
            inst.setPlacementStatus("PLACED")
            n += 1
    print(f"{n} anchored cells released to PLACED")

if __name__ == "__main__":
    cli()

