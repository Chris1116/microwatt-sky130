# For each violating (net, pin, layer): build the connected metal that exists when <layer> is etched
# (that layer and all below, joined by vias), and list which pins / diodes sit on it.
import re, sys
ORDER = ["li1", "met1", "met2", "met3", "met4", "met5"]
VIOL = {"net154757": ("_317178_", "met2"), "_195992_": ("_310780_", "met1"),
        "net212546": ("_237484_", "met1"), "net142267": ("_442264_", "met1")}
CELLW = {"diode_2": 0.92}
# cell locations from net.txt
cells = {}
cur = None
for l in open("net.txt"):
    m = re.match(r"=== NET (\S+)", l)
    if m: cur = m.group(1); cells[cur] = []; continue
    m = re.match(r"\s+ITERM (\S+)/(\S+) master=(\S+) io=\S+ loc=\(([\d.]+),([\d.]+)\)", l)
    if m: cells[cur].append((m.group(1), m.group(3).replace("sky130_fd_sc_hd__", ""), float(m.group(4)), float(m.group(5))))
# wires
wires = {}; cur = None
for l in open("wire.txt"):
    if l.startswith("====="): cur = l.split()[1]; wires[cur] = []; continue
    if cur and l.strip(): wires[cur].append(l.strip())
def parse(lines):
    segs = []; vias = []
    for l in lines:
        m = re.match(r"\w+\[(\w+)\](.*)", l)
        if not m: continue
        layer = m.group(1); prev = None
        for tok in re.findall(r"\(([\d.]+),([\d.]+)\)|-(?:TECH_)?VIA:\S+?->(\w+)", m.group(2)):
            if tok[2]:
                newl = tok[2]
                if prev: vias.append((layer, newl, prev))
                layer = newl
                continue
            p = (float(tok[0]), float(tok[1]))
            if prev and layer: segs.append((layer, prev, p))
            prev = p
    return segs, vias
def near(p, q, tol=0.05): return abs(p[0]-q[0]) <= tol and abs(p[1]-q[1]) <= tol
def on_seg(p, s):
    (a, b) = s[1], s[2]
    return (min(a[0],b[0])-0.05 <= p[0] <= max(a[0],b[0])+0.05) and (min(a[1],b[1])-0.05 <= p[1] <= max(a[1],b[1])+0.05)
for net, (pin_inst, vlayer) in VIOL.items():
    segs, vias = parse(wires[net])
    lim = ORDER.index(vlayer)
    S = [s for s in segs if s[0] in ORDER and ORDER.index(s[0]) <= lim]
    V = [v for v in vias if all(x in ORDER and ORDER.index(x) <= lim for x in v[:2])]
    n = len(S); par = list(range(n))
    def f(i):
        while par[i] != i: par[i] = par[par[i]]; i = par[i]
        return i
    def u(i, j): par[f(i)] = f(j)
    for i in range(n):
        for j in range(i+1, n):
            a, b = S[i], S[j]
            if a[0] == b[0] and (on_seg(a[1], b) or on_seg(a[2], b) or on_seg(b[1], a) or on_seg(b[2], a)): u(i, j)
    for (l1, l2, p) in V:
        idx = [i for i in range(n) if S[i][0] in (l1, l2) and on_seg(p, S[i])]
        for k in idx[1:]: u(idx[0], k)
    # cell membership: a met1/li segment endpoint inside the cell box (width ~ 1-8 um, height 2.72)
    def touches(c):
        name, master, x, y = c
        w = 0.92 if "diode" in master else 8.0
        return {f(i) for i in range(n) if S[i][0] in ("li1", "met1") and any(x-0.2 <= p[0] <= x+w+0.2 and y-0.2 <= p[1] <= y+2.92 for p in (S[i][1], S[i][2]))}
    pincell = [c for c in cells[net] if c[0] == pin_inst][0]
    comps = touches(pincell)
    # pick component that has the most vlayer length
    def length(r, layer): return sum(abs(S[i][1][0]-S[i][2][0]) + abs(S[i][1][1]-S[i][2][1]) for i in range(n) if f(i) == r and S[i][0] == layer)
    r = max(comps, key=lambda r: length(r, vlayer)) if comps else None
    print(f"===== {net}: violating pin {pin_inst} on {vlayer}")
    if r is None: print("  (pin not matched to wire)"); continue
    print(f"  island at {vlayer} etch: {vlayer} length {length(r, vlayer):.1f} um, met1 length {length(r,'met1'):.1f} um")
    xs = [p[0] for i in range(n) if f(i) == r for p in S[i][1:]]; ys = [p[1] for i in range(n) if f(i) == r for p in S[i][1:]]
    print(f"  island bbox x {min(xs):.1f}-{max(xs):.1f}  y {min(ys):.1f}-{max(ys):.1f}")
    on = [c for c in cells[net] if r in touches(c)]
    off = [c for c in cells[net] if r not in touches(c)]
    print("  ON island :", ", ".join(f"{c[0]}({c[1]})" for c in on))
    dio_off = [c for c in off if "diode" in c[1]]
    print(f"  diodes NOT on island: {len(dio_off)} -> " + ", ".join(f"({c[2]:.0f},{c[3]:.0f})" for c in dio_off))
    # how do diodes join: higher layer?
    above = [s for s in segs if ORDER.index(s[0]) > lim]
    print(f"  segments above {vlayer} in net: " + ", ".join(f"{s[0]} {s[1]}-{s[2]}" for s in above[:6]))
