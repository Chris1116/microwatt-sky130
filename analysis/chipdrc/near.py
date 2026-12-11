import os, odb
db = odb.dbDatabase.create(); odb.read_db(db, os.environ["ODB"])
blk = db.getChip().getBlock(); tech = db.getTech()
X0, Y0, R = 3029.6, 1368.27, 2.0
u = lambda v: int(v*1000)
box = (u(X0-R), u(Y0-R), u(X0+R), u(Y0+R))
def hit(b): return not (b.xMax()<box[0] or b.xMin()>box[2] or b.yMax()<box[1] or b.yMin()>box[3])
def fmt(b): return f"({b.xMin()/1000:.3f},{b.yMin()/1000:.3f})-({b.xMax()/1000:.3f},{b.yMax()/1000:.3f})"
core = [i for i in blk.getInsts() if i.getMaster().isBlock()]
for inst in core:
    for it in inst.getITerms():
        for mpin in it.getMTerm().getMPins():
            for g in mpin.getGeometry():
                lay = g.getTechLayer()
                if lay is None or lay.getName() not in ("met2","met3","met4"): continue
                t = inst.getTransform(); r = odb.Rect(g.xMin(), g.yMin(), g.xMax(), g.yMax()); t.apply(r)
                if hit(r): print("PIN", inst.getName(), it.getMTerm().getName(), lay.getName(), fmt(r), "net=", it.getNet().getName() if it.getNet() else None)
    for ob in inst.getMaster().getObstructions():
        lay = ob.getTechLayer()
        if lay and lay.getName()=="met3":
            t = inst.getTransform(); r = odb.Rect(ob.xMin(), ob.yMin(), ob.xMax(), ob.yMax()); t.apply(r)
            if hit(r): print("OBS", inst.getName(), lay.getName(), fmt(r))
for net in blk.getNets():
    for sw in [net.getWire()] if net.getWire() else []:
        for s in [sw]:
            pass
    w = net.getWire()
    if not w: continue
    shapes = odb.dbWireShapeItr() if hasattr(odb,"dbWireShapeItr") else None
    it = odb.dbWireShapeItr(); it.begin(w)
    while True:
        s = odb.dbShape()
        if not it.next(s): break
        lay = s.getTechLayer() if not s.isVia() else None
        if s.isVia():
            b = s.getBox(); 
            if hit(b): print("VIA", net.getName(), s.getTechVia().getName() if s.getTechVia() else s.getVia().getName(), fmt(b))
            continue
        if lay and lay.getName() in ("met2","met3","met4"):
            b = s.getBox()
            if hit(b): print("WIRE", net.getName(), lay.getName(), fmt(b))
