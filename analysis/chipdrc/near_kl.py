import pya, os
ly = pya.Layout(); ly.read(os.environ["GDS"])
top = ly.top_cell(); dbu = ly.dbu
X0, Y0, R = 3029.6, 1368.27, 1.5
box = pya.Box(int((X0-R)/dbu), int((Y0-R)/dbu), int((X0+R)/dbu), int((Y0+R)/dbu))
for name,(l,d) in {"met3":(70,20),"met3pin":(70,16),"met3lbl":(70,5),"via2":(69,44),"via3":(70,44),"met2":(69,20),"met4":(71,20)}.items():
    li = ly.find_layer(l, d)
    if li is None: continue
    it = top.begin_shapes_rec_touching(li, box)
    while not it.at_end():
        sh = it.shape(); b = sh.bbox().transformed(it.trans())
        path = it.cell().name
        txt = (" text="+sh.text_string) if sh.is_text() else ""
        print(f"{name:8s} cell={path:28s} ({b.left*dbu:.3f},{b.bottom*dbu:.3f})-({b.right*dbu:.3f},{b.top*dbu:.3f}){txt}")
        it.next()
