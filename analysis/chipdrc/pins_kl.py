import pya, os
ly = pya.Layout(); ly.read(os.environ["GDS"]); top = ly.top_cell(); dbu = ly.dbu
W = top.bbox().right
m3 = ly.find_layer(70,20); m3p = ly.find_layer(70,16)
pins = [s.bbox() for s in top.shapes(m3p).each() if s.bbox().right >= W - 10]
reg = pya.Region(top.begin_shapes_rec(m3))
risky = 0
for p in pins:
    near = reg.interacting(pya.Region(p))
    for b in [x.bbox() for x in near.each()]:
        if b.right >= p.right - 10 and (b.top > p.top or b.bottom < p.bottom):
            risky += 1
            print(f"overhang pin y=({p.bottom*dbu:.3f},{p.top*dbu:.3f}) shape y=({b.bottom*dbu:.3f},{b.top*dbu:.3f}) over_top={(b.top-p.top)*dbu:.3f} over_bot={(p.bottom-b.bottom)*dbu:.3f}")
            break
print("RIGHT-EDGE met3 pins:", len(pins), "with overhang:", risky)
