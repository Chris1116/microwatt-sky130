# KLayout batch script: render a labeled die shot of chip_top.
#   klayout -zz -r render_dieshot.py -rd gds=... -rd lyp=... -rd cells=... -rd out=... -rd outraw=...
# Labels are drawn as polygons on extra layers (1000-1004) of the in-memory layout only;
# the GDS file on disk is never modified.
import pya

gds = gds; lyp = lyp; cells = cells; out = out; outraw = outraw  # noqa: F821 (from -rd)

W_PX = 2600                       # image width in pixels
BOX = pya.DBox(-60, -60, 3220, 4340)  # view window in um (die is 0,0 - 3160,4280)
H_PX = int(W_PX * BOX.height() / BOX.width())

lv = pya.LayoutView()
lv.set_config("background-color", "#000000")
lv.set_config("grid-visible", "false")
lv.set_config("text-visible", "false")
lv.set_config("cell-box-visible", "false")
cv_idx = lv.load_layout(gds, True)
lv.max_hier()
lv.load_layer_props(lyp)
cv = lv.cellview(cv_idx)
ly = cv.layout()
top = cv.cell
dbu = ly.dbu
print("layout loaded; top =", top.name, "dbu =", dbu)

# --- find layers whose extent covers most of the die (boundary / marker layers) ---
die_area = 3160.0 * 4280.0
big = []
for li in ly.layer_indexes():
    info = ly.get_info(li)
    bb = top.dbbox_per_layer(li)
    if bb.empty():
        continue
    # sum of top-level shape area only (marker layers are usually big top-level boxes)
    frac = bb.area() / die_area
    if frac > 0.5:
        big.append((info.layer, info.datatype, round(frac, 2)))
print("layers with extent > 50% of die:", big)

HIDE_LAYERS = {235, 81}          # prBoundary, areaid.* : outline/marker layers drawn as solid fill
hidden = []
it = lv.begin_layers()
while not it.at_end():
    lp = it.current()
    if lp.source_layer in HIDE_LAYERS and lp.visible:
        new = lp.dup()
        new.visible = False
        lv.set_layer_properties(it, new)
        hidden.append("%d/%d" % (lp.source_layer, lp.source_datatype))
    it.next()
print("hidden layers:", hidden)

lv.zoom_box(BOX)
lv.save_image(outraw, W_PX, H_PX)
print("saved raw", outraw)

def um(v):
    return int(round(v / dbu))

def frame(x0, y0, x1, y1, w):
    outer = pya.Region(pya.Box(um(x0), um(y0), um(x1), um(y1)))
    inner = pya.Region(pya.Box(um(x0 + w), um(y0 + w), um(x1 - w), um(y1 - w)))
    return outer - inner

tg = pya.TextGenerator.default_generator()

def text(s, x, y, h):
    mag = h / tg.dheight()
    r = tg.text(s, dbu, mag)
    return r.moved(pya.Vector(um(x), um(y)))

L_FRAME_CORE = ly.layer(pya.LayerInfo(1000, 0))
L_FRAME_SRAM = ly.layer(pya.LayerInfo(1001, 0))
L_GLUE = ly.layer(pya.LayerInfo(1002, 0))
L_TEXTBG = ly.layer(pya.LayerInfo(1003, 0))
L_TEXT = ly.layer(pya.LayerInfo(1004, 0))

S = top.shapes
# outlines: die, core macro, SRAMs
S(L_FRAME_CORE).insert(frame(130, 130, 3030, 3730, 10))
S(L_FRAME_CORE).insert(frame(0, 0, 3160, 4280, 6))
SW, SH = 387.870, 306.775
for x in (2050, 2600):
    S(L_FRAME_SRAM).insert(frame(x, 3890, x + SW, 3890 + SH, 8))

# glue logic cells (real logic only: FFs + gates), drawn as 22 um squares
n = 0
for line in open(cells):
    p = line.split()
    if len(p) < 3:
        continue
    x, y = float(p[1]) / 1000.0, float(p[2]) / 1000.0
    S(L_GLUE).insert(pya.Box(um(x - 11), um(y - 11), um(x + 11), um(y + 11)))
    n += 1
print("glue cells marked:", n)

# glue cluster outlines
pts = [(float(p[1]) / 1000.0, float(p[2]) / 1000.0) for p in (l.split() for l in open(cells)) if len(p) >= 3]
groups = {
    "left":   [q for q in pts if q[0] < 130],
    "right":  [q for q in pts if q[0] > 3030],
    "bottom": [q for q in pts if 130 <= q[0] <= 3030 and q[1] < 130],
    "top":    [q for q in pts if 130 <= q[0] <= 3030 and q[1] > 3730],
}
for name, side in groups.items():
    if side:
        xs = [q[0] for q in side]; ys = [q[1] for q in side]
        S(L_GLUE).insert(frame(min(xs) - 25, min(ys) - 25, max(xs) + 35, max(ys) + 35, 6))
        print("glue cluster", name, "bbox", min(xs), min(ys), max(xs), max(ys), "cells", len(side))

labels = [
    # text, x, y, height  (um)
    ("CORE  microwatt_top  2900 x 3600 um", 420, 3300, 95),
    ("timing-driven placement, I16/D16, 47 ns", 420, 3150, 70),
    ("SRAM lo", 2095, 4000, 70),
    ("SRAM hi", 2645, 4000, 70),
    ("CF_SRAM_1024x32", 2075, 3920, 38),
    ("CF_SRAM_1024x32", 2625, 3920, 38),
    ("<- GLUE: boot ROM", 160, 1300, 70),
    ("(18 FF + gates, left channel)", 160, 1210, 45),
    ("GLUE: SRAM data path", 2020, 1560, 70),
    ("(64 and2 + gates, right channel) ->", 1720, 1470, 45),
    ("ECEN 689 Team 4   chip_top   3160 x 4280 um", 150, 4120, 52),
    ("GLUE: bottom channel", 820, 280, 55),
    ("(1 FF + 1 gate, below core)  v", 820, 205, 40),
    ("RUN_CHIP_PTD47_H3600", 150, 4030, 45),
]
for s, x, y, h in labels:
    t = text(s, x, y, h)
    bg = pya.Region(t.bbox().enlarged(um(12), um(12)))
    S(L_TEXTBG).insert(bg)
    S(L_TEXT).insert(t)

def add_lp(src, fill, frame_c, dither, width=1):
    lp = pya.LayerPropertiesNode()
    lp.source = src
    lp.fill_color = fill
    lp.frame_color = frame_c
    lp.dither_pattern = dither
    lp.width = width
    lv.insert_layer(lv.end_layers(), lp)

add_lp("1000/0@%d" % (cv_idx + 1), 0x00ffff, 0x00ffff, 0, 1)
add_lp("1001/0@%d" % (cv_idx + 1), 0xffff00, 0xffff00, 0, 1)
add_lp("1002/0@%d" % (cv_idx + 1), 0x33ff33, 0x33ff33, 0, 1)
add_lp("1003/0@%d" % (cv_idx + 1), 0x000000, 0x000000, 0, 1)
add_lp("1004/0@%d" % (cv_idx + 1), 0xffffff, 0xffffff, 0, 1)

lv.zoom_box(BOX)
lv.save_image(out, W_PX, H_PX)
print("saved labeled", out, W_PX, "x", H_PX)
