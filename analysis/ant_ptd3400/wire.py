import os, odb
db = odb.dbDatabase.create(); odb.read_db(db, os.environ["ODB"])
blk = db.getChip().getBlock()
names = {getattr(odb.dbWireDecoder, k): k for k in dir(odb.dbWireDecoder) if k.isupper()}
for nn in os.environ["NETS"].split():
    net = blk.findNet(nn)
    d = odb.dbWireDecoder(); d.begin(net.getWire())
    layer = None; out = [f"===== {nn}"]
    while True:
        op = d.next()
        n = names.get(op, str(op))
        if n == "END_DECODE": break
        if n in ("PATH", "JUNCTION", "SHORT", "VWIRE"):
            layer = d.getLayer().getName(); out.append(f"\n{n}[{layer}]")
        elif n in ("POINT", "POINT_EXT"):
            p = d.getPoint(); out.append(f" ({p[0]/1000:.2f},{p[1]/1000:.2f})")
        elif n in ("VIA", "TECH_VIA"):
            v = d.getVia() if n == "VIA" else d.getTechVia()
            layer = d.getLayer().getName(); out.append(f" -{n}:{v.getName()}->{layer}")
        elif n == "ITERM":
            it = d.getITerm(); out.append(f" <{it.getInst().getName()}/{it.getMTerm().getName()}>")
        elif n == "RECT":
            out.append(" rect")
    print("".join(out)); print()
