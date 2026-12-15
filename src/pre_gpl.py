import click
from reader import click_odb

# --- Configurable Grid Parameters ---
COLS = 4
ROWS = 2
SPI_LEFT_MARGIN_FRAC = 0.15  # Reserve left 15% of core width for SPI & IO pins
SUB_COLS = 4                 # Spread the 8 flops in a 4x2 sub-grid inside each tile
SUB_ROWS = 2
SUB_SPACING_UM = 45.0        # ~45 um spacing between flops inside a tile

@click.command()
@click_odb
def cli(reader):
    print("=== HELLO FROM PRE-GLOBAL PLACEMENT HOOK ===")
    block = reader.block
    dbu = block.getDbUnitsPerMicron()

    core = block.getCoreArea()
    core_x1, core_y1 = core.xMin(), core.yMin()
    core_x2, core_y2 = core.xMax(), core.yMax()

    # Exact CoreSite pitch (480 x 3780 DBU on IHP SG13CMOS5L)
    rows = block.getRows()
    site_w = rows[0].getSite().getWidth() if rows else int(0.48 * dbu)
    site_h = rows[0].getSite().getHeight() if rows else int(3.78 * dbu)

    fab_x1 = core_x1 + int((core_x2 - core_x1) * SPI_LEFT_MARGIN_FRAC)
    cell_w = (core_x2 - fab_x1) / COLS
    cell_h = (core_y2 - core_y1) / ROWS
    step_dbu = int(SUB_SPACING_UM * dbu)

    total_anchored = 0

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

            flop_insts.sort(key=lambda inst: inst.getName())

            cx = fab_x1 + (x - 0.5) * cell_w
            cy = core_y1 + (y - 0.5) * cell_h

            for idx, inst in enumerate(flop_insts):
                sub_x = idx % SUB_COLS
                sub_y = idx // SUB_COLS
                raw_x = cx + (sub_x - (SUB_COLS - 1) / 2.0) * step_dbu
                raw_y = cy + (sub_y - (SUB_ROWS - 1) / 2.0) * step_dbu

                px = int(core_x1 + round((raw_x - core_x1) / site_w) * site_w)
                py = int(core_y1 + round((raw_y - core_y1) / site_h) * site_h)

                inst.setOrigin(px, py)
                inst.setPlacementStatus("PLACED")

            total_anchored += len(flop_insts)
            print(
                f"Tile X{x}Y{y}: anchored {len(flop_insts)} flops "
                f"around ({cx/dbu:.1f}, {cy/dbu:.1f}) um"
            )

    print(f"Total anchored LUT flops: {total_anchored}")
    print("=== END PRE-GLOBAL PLACEMENT HOOK ===")

if __name__ == "__main__":
    cli()

