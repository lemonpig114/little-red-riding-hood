"""Assemble visual comparison sheets, 25% tonal miniature checks, 100% understory detail crops,
and 3D evidence panels for Act I 3D Midground acceptance (Brief §03 & §08).
Run: py tools/dawn_midground_pack.py
"""
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "exports/dawn/midground/baseline"
PREV = ROOT / "exports/dawn/midground/prev_3d"
FIN = ROOT / "exports/dawn/midground/final"
OUT = ROOT / "exports/dawn/midground/sheets"
OUT.mkdir(parents=True, exist_ok=True)


def load_rgb(p, size=None):
    im = Image.open(p).convert("RGB")
    if size and im.size != size:
        im = im.resize(size, Image.Resampling.LANCZOS)
    return im


def label_bar(im, text, bar_h=34):
    w, h = im.size
    out = Image.new("RGB", (w, h + bar_h), (28, 25, 24))
    out.paste(im, (0, bar_h))
    d = ImageDraw.Draw(out)
    d.text((14, 8), text, fill=(248, 232, 198))
    return out


def side_by_side(left_path, right_path, left_lbl, right_lbl, out_name, scale=0.75):
    a = load_rgb(left_path)
    b = load_rgb(right_path, a.size)
    sz = (int(a.width * scale), int(a.height * scale))
    a = label_bar(a.resize(sz, Image.Resampling.LANCZOS), left_lbl)
    b = label_bar(b.resize(sz, Image.Resampling.LANCZOS), right_lbl)
    gap = 10
    canvas = Image.new("RGB", (a.width + b.width + gap, a.height), (18, 16, 16))
    canvas.paste(a, (0, 0))
    canvas.paste(b, (a.width + gap, 0))
    canvas.save(OUT / out_name, quality=92)
    print("packed", out_name)


def grid_sheet(items, cols, out_name, cell_w=640, cell_h=360):
    rows = (len(items) + cols - 1) // cols
    gap = 8
    bar_h = 30
    cw, ch = cell_w, cell_h + bar_h
    canvas = Image.new("RGB", (cols * cw + (cols - 1) * gap, rows * ch + (rows - 1) * gap), (18, 16, 16))
    for i, (path, lbl) in enumerate(items):
        if not path.exists():
            continue
        im = load_rgb(path, (cell_w, cell_h))
        im = label_bar(im, lbl, bar_h=bar_h)
        r_i, c_i = i // cols, i % cols
        canvas.paste(im, (c_i * (cw + gap), r_i * (ch + gap)))
    canvas.save(OUT / out_name, quality=92)
    print("packed", out_name)


def main():
    # 1. FIRST SHOWCASE (Brief §08): 01_forest.png spot — Full Before vs After + 25% Miniature + 100% Understory Crop!
    side_by_side(
        BASE / "ref01_full.png", FIN / "ref01_full.png",
        "BEFORE (2D Painted Plates) - 01_forest Spot",
        "AFTER (Real 3D Gouache Midground) - 01_forest Spot",
        "01_compare_forest_full.jpg", scale=0.75,
    )

    # 25% miniature tonal/value/silhouette check + 100% understory detail crop!
    b0 = load_rgb(BASE / "ref01_full.png")
    f0 = load_rgb(FIN / "ref01_full.png")
    mini_sz = (b0.width // 4, b0.height // 4)
    crop_box = (120, 260, 760, 620)  # 640x360 100% understory, flowers, shrubs, tree roots!
    canvas = Image.new("RGB", (1300, 620), (20, 18, 18))
    d = ImageDraw.Draw(canvas)
    d.text((16, 10), "25% Miniature Value/Silhouette Check (Left: Before 2D | Right: After 3D)", fill=(248, 232, 198))
    canvas.paste(b0.resize(mini_sz, Image.Resampling.LANCZOS), (16, 38))
    canvas.paste(f0.resize(mini_sz, Image.Resampling.LANCZOS), (360, 38))
    b1 = load_rgb(BASE / "14_bridge_center.png")
    f1 = load_rgb(FIN / "14_bridge_center.png")
    canvas.paste(b1.resize(mini_sz, Image.Resampling.LANCZOS), (696, 38))
    canvas.paste(f1.resize(mini_sz, Image.Resampling.LANCZOS), (1036 - 56, 38))
    d.text((16, 228), "100% Understory Detail Crop (Left: Before 2D | Right: After 3D - Roots, Shrubs, Flowers, Brushwork)", fill=(248, 232, 198))
    canvas.paste(b0.crop(crop_box), (16, 254))
    canvas.paste(f0.crop(crop_box), (664, 254))
    canvas.save(OUT / "02_forest_25pct_and_100pct_detail.jpg", quality=93)
    print("packed 02_forest_25pct_and_100pct_detail.jpg")

    # 2. Forest 3D Proofs Sheet (Hidden FG Birches, Orbit -20/+20, Clay, Wireframe, Object-ID, Depth, 3D Disabled)
    grid_sheet([
        (FIN / "forest_no_fg_birches.png", "Forest Full 3D (Foreground Birches Hidden)"),
        (FIN / "ref01_3d_disabled.png", "3D Disabled Proof (Zero Duplicate 2D Forest Remains)"),
        (FIN / "forest_orbit_m20.png", "Debug Camera Orbit -20 deg Left"),
        (FIN / "forest_orbit_p20.png", "Debug Camera Orbit +20 deg Right"),
        (FIN / "forest_clay.png", "3D Clay / Graybox Geometry Proof"),
        (FIN / "forest_wireframe.png", "3D GPU Wireframe Proof"),
        (FIN / "forest_id.png", "3D Object-ID False-Color Map"),
        (FIN / "forest_depth.png", "3D Linear Camera Depth Map"),
    ], cols=2, out_name="03_forest_3d_proofs.jpg", cell_w=640, cell_h=360)

    # 3. Grandma's Cottage & Bridge Before vs After + Full 3D Evidence Sheet
    side_by_side(
        BASE / "14_bridge_center.png", FIN / "14_bridge_center.png",
        "BEFORE (2D Painted Downs) - Bridge Center & Grandma's Cottage",
        "AFTER (Real 3D Cottage, 3 Oaks, Hillside & Hedge) - Bridge Center",
        "04_compare_bridge_cottage.jpg", scale=0.75,
    )
    grid_sheet([
        (FIN / "cottage_official.png", "Grandma's Cottage & 3 Oaks (Official Camera)"),
        (FIN / "bridge_3d_disabled.png", "3D Disabled Proof (Zero Duplicate 2D Cottage/Hill)"),
        (FIN / "cottage_orbit_m20.png", "Debug Camera Orbit -20 deg Left"),
        (FIN / "cottage_orbit_p20.png", "Debug Camera Orbit +20 deg Right"),
        (FIN / "cottage_clay.png", "3D Clay / Graybox Proof"),
        (FIN / "cottage_wireframe.png", "3D GPU Wireframe Proof"),
        (FIN / "cottage_id.png", "3D Object-ID False-Color Map"),
        (FIN / "cottage_depth.png", "3D Linear Camera Depth Map"),
    ], cols=2, out_name="05_cottage_3d_proofs.jpg", cell_w=640, cell_h=360)

    # 4. Route-Wide Before vs After Comparisons (River Window, East Bridge, East End, Flower Hill, Forest Entry, Wolf, Overlook)
    grid_sheet([
        (BASE / "12_first_river.png", "BEFORE - First River Window (x19240)"),
        (FIN / "12_first_river.png", "AFTER 3D - First River Window (x19240)"),
        (BASE / "15_east_bridge.png", "BEFORE - East Bridge (x22450)"),
        (FIN / "15_east_bridge.png", "AFTER 3D - East Bridge (x22450)"),
        (BASE / "16_east_end.png", "BEFORE - East End (x23650)"),
        (FIN / "16_east_end.png", "AFTER 3D - East End (x23650)"),
        (BASE / "10_flower_hill.png", "BEFORE - Flower Hill (x16985)"),
        (FIN / "10_flower_hill.png", "AFTER 3D - Flower Hill (x16985)"),
    ], cols=2, out_name="06_compare_route_second_half.jpg", cell_w=640, cell_h=360)

    grid_sheet([
        (BASE / "03_forest_entry.png", "BEFORE - Early Forest Entry (x7360)"),
        (FIN / "03_forest_entry.png", "AFTER 3D - Early Forest Entry (x7360)"),
        (BASE / "04_wolf_meet.png", "BEFORE - Wolf Encounter (x8120)"),
        (FIN / "04_wolf_meet.png", "AFTER 3D - Wolf Encounter (x8120)"),
        (BASE / "06_overlook.png", "BEFORE - Fork Overlook (x13060)"),
        (FIN / "06_overlook.png", "AFTER 3D - Fork Overlook (x13060)"),
        (BASE / "02_pasture.png", "BEFORE - Windmill Pasture (x4580)"),
        (FIN / "02_pasture.png", "AFTER 3D - Windmill Pasture (x4580)"),
    ], cols=2, out_name="07_compare_route_first_half.jpg", cell_w=640, cell_h=360)

    # 5. Lighting Angle Comparisons + Shadow Calibration + Dusk Return
    grid_sheet([
        (FIN / "forest_sun_morning.png", "Forest Same Camera - High Morning Sun"),
        (FIN / "forest_sun_sunset.png", "Forest Same Camera - Low Golden Sunset"),
        (FIN / "cottage_sun_morning.png", "Grandma's Cottage Same Camera - High Morning Sun"),
        (FIN / "cottage_sun_sunset.png", "Grandma's Cottage Same Camera - Low Golden Sunset"),
        (FIN / "shadow_calibration.png", "Shadow Calibration Rig (3m Vertical Pole + Flat Pad)"),
        (FIN / "dusk_return_woods.png", "Dusk Return Walk (Bridge -> Birch Woods, Sun Unflipped)"),
    ], cols=2, out_name="08_lighting_angles_and_calibration.jpg", cell_w=640, cell_h=360)

    # 6. 3-Way Comparisons (Original 2D | Previous 3D | Updated Riverbank/Meadow 3D)
    if PREV.exists():
        grid_sheet([
            (BASE / "14_bridge_center.png", "ORIGINAL 2D - Bridge Center"),
            (PREV / "14_bridge_center.png", "BEFORE (Prev 3D) - Bridge Center"),
            (FIN / "14_bridge_center.png",  "AFTER (New 3D) - Bridge Center"),
            (BASE / "13_west_bridge.png",   "ORIGINAL 2D - West Bridge"),
            (PREV / "13_west_bridge.png",   "BEFORE (Prev 3D) - West Bridge"),
            (FIN / "13_west_bridge.png",    "AFTER (New 3D) - West Bridge"),
            (BASE / "15_east_bridge.png",   "ORIGINAL 2D - East Bridge"),
            (PREV / "15_east_bridge.png",   "BEFORE (Prev 3D) - East Bridge"),
            (FIN / "15_east_bridge.png",    "AFTER (New 3D) - East Bridge"),
            (BASE / "12_first_river.png",   "ORIGINAL 2D - First River Window"),
            (PREV / "12_first_river.png",   "BEFORE (Prev 3D) - First River Window"),
            (FIN / "12_first_river.png",    "AFTER (New 3D) - First River Window"),
        ], cols=3, out_name="09_riverbank_3way_compare.jpg", cell_w=540, cell_h=304)

        grid_sheet([
            (BASE / "03_forest_entry.png",  "ORIGINAL 2D - Forest Entry (x7360)"),
            (PREV / "03_forest_entry.png",  "BEFORE (Prev 3D) - Forest Entry"),
            (FIN / "03_forest_entry.png",   "AFTER (New 3D) - Forest Entry"),
            (BASE / "04_wolf_meet.png",     "ORIGINAL 2D - Wolf Encounter (x8120)"),
            (PREV / "04_wolf_meet.png",     "BEFORE (Prev 3D) - Wolf Encounter"),
            (FIN / "04_wolf_meet.png",      "AFTER (New 3D) - Wolf Encounter"),
            (BASE / "10_flower_hill.png",   "ORIGINAL 2D - Flower Hill (x16985)"),
            (PREV / "10_flower_hill.png",   "BEFORE (Prev 3D) - Flower Hill"),
            (FIN / "10_flower_hill.png",    "AFTER (New 3D) - Flower Hill"),
            (BASE / "ref01_full.png",       "ORIGINAL 2D - Birch Woods (01_forest)"),
            (PREV / "ref01_full.png",       "BEFORE (Prev 3D) - Birch Woods"),
            (FIN / "ref01_full.png",        "AFTER (New 3D) - Birch Woods"),
        ], cols=3, out_name="10_early_and_flowerhill_3way.jpg", cell_w=540, cell_h=304)

        grid_sheet([
            (FIN / "walk_19350_river.png",        "Continuous Walk x=19350 (River Approach)"),
            (FIN / "walk_20650_west_bridge.png",  "Continuous Walk x=20650 (West Bridge Zoom)"),
            (FIN / "walk_21550_bridge_mid.png",   "Continuous Walk x=21550 (Bridge Center Zoom)"),
            (FIN / "walk_22550_east_bridge.png",  "Continuous Walk x=22550 (East Bridge Zoom)"),
            (FIN / "walk_23600_east_end.png",     "Continuous Walk x=23600 (East End)"),
            (FIN / "walk_return_21550_bridge.png","Return Walk x=21550 (Dusk Persistence & Parallax)"),
        ], cols=2, out_name="11_continuous_walk_and_return.jpg", cell_w=640, cell_h=360)

    print("ALL COMPARISON SHEETS PACKED")


if __name__ == "__main__":
    main()
