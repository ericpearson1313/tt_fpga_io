import odb
import click
from reader import click_odb

# --- Configurable Grid Parameters ---
COLS = 4
ROWS = 2
SPI_LEFT_MARGIN_FRAC = 0.15  # Reserve left 15% of core width for SPI & IO pins
BOX_W_UM = 200.0             # Width of each SUGGESTED region (um)
BOX_H_UM = 100.0             # Height of each SUGGESTED region (um)


@click.command()
@click_odb
def cli(reader):
    print("=== HELLO FROM PRE-GLOBAL PLACEMENT HOOK ===")
    block = reader.block
    dbu = block.getDbUnitsPerMicron()

    # Query usable core bounding box (in DBU)
    core = block.getCoreArea()
    core_x1, core_y1 = core.xMin(), core.yMin()
    core_x2, core_y2 = core.xMax(), core.yMax()

    total_w = core_x2 - core_x1
    total_h = core_y2 - core_y1

    fab_x1 = core_x1 + int(total_w * SPI_LEFT_MARGIN_FRAC)
    fab_w = core_x2 - fab_x1

    cell_w = fab_w / COLS
    cell_h = total_h / ROWS
    half_box_w = int((BOX_W_UM * dbu) / 2.0)
    half_box_h = int((BOX_H_UM * dbu) / 2.0)

    print(
        f"Core Area (um): X=[{core_x1/dbu:.1f}..{core_x2/dbu:.1f}], "
        f"Y=[{core_y1/dbu:.1f}..{core_y2/dbu:.1f}]"
    )

    total_assigned = 0

    for x in range(1, COLS + 1):
        for y in range(1, ROWS + 1):
            tile_tag = f"Tile_X{x}Y{y}_LUT4AB"
            flop_insts = []

            for net in block.getNets():
                net_name = net.getName()
                if tile_tag in net_name and "LUT_flop" in net_name:
                    for iterm in net.getITerms():
                        if iterm.isOutputSignal():
                            flop_insts.append(iterm.getInst())

            # Center the 200x100 um SUGGESTED box inside slot (x, y)
            cx = fab_x1 + (x - 0.5) * cell_w
            cy = core_y1 + (y - 0.5) * cell_h
            rx1, ry1 = int(cx - half_box_w), int(cy - half_box_h)
            rx2, ry2 = int(cx + half_box_w), int(cy + half_box_h)

            region = odb.dbRegion_create(block, f"region_X{x}Y{y}")
            region.setRegionType("SUGGESTED")
            odb.dbBox_create(region, rx1, ry1, rx2, ry2)

            group = odb.dbGroup_create(region, f"group_X{x}Y{y}")
            for inst in flop_insts:
                group.addInst(inst)

            total_assigned += len(flop_insts)
            print(
                f"Tile X{x}Y{y}: flops={len(flop_insts)}, "
                f"type={region.getRegionType()}, "
                f"box=({rx1/dbu:.1f}, {ry1/dbu:.1f})-({rx2/dbu:.1f}, {ry2/dbu:.1f}) um"
            )

    print(f"Total assigned LUT flops: {total_assigned}")
    print("=== END PRE-GLOBAL PLACEMENT HOOK ===")


if __name__ == "__main__":
    cli()

