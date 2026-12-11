#!/usr/bin/env python3
# KLayout DRC errors of a chip run, by rule and by region. Run from the project folder:
#   python3 lab12/drc_where.py                                    -> your frozen run
#   python3 lab12/drc_where.py chip/runs/RUN_2026-11-08_22-19-27  -> any other run
import glob, json, os, re, sys
import xml.etree.ElementTree as ET
from collections import Counter

P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = sys.argv[1] if len(sys.argv) > 1 else open(os.path.join(P, "lab12/FROZEN_RUN.txt")).read().strip()
chip = json.load(open(R + "/final/metrics.json"))
core = json.load(open(os.path.join(P, "macro_kit/metrics.json")))
n_chip = chip.get("klayout__drc_error__count")
n_core = core.get("klayout__drc_error__count")
print("run:", R)
print("chip KLayout DRC errors            :", n_chip)
print("chip router violations             :", chip.get("route__drc_errors"))
print("core macro KLayout errors (Lab 10) :", n_core)
print("core router violations (Lab 10)    :", core.get("route__drc_errors"))
if n_chip is None:
    sys.exit("This run has no KLayout DRC result - it did not finish signoff. Pick another run.")
if n_chip == 0:
    print("CLEAN - this run passes the KLayout gate.")
    sys.exit(0)

def lef_text(path):
    # the run records the LEF by absolute path in the launching member's home
    if not os.access(path, os.R_OK):
        path = os.path.join(P, "chip/macros", os.path.basename(path))
    return open(path).read()

boxes = []
for m in json.load(open(R + "/resolved.json"))["MACROS"].values():
    w, h = map(float, re.search(r"SIZE +([\d.]+) +BY +([\d.]+)", lef_text(m["lef"][0])).groups())
    for inst, i in m["instances"].items():
        x, y = float(i["location"][0]), float(i["location"][1])
        boxes.append((inst, x, y, x + w, y + h))

desc, count, example, samples = {}, Counter(), {}, {}
for _, el in ET.iterparse(glob.glob(R + "/*-klayout-drc/reports/drc.klayout.lyrdb")[0]):
    if el.tag == "category" and el.find("name") is not None:
        desc[el.findtext("name")] = (el.findtext("description") or "").strip()
    elif el.tag == "item":
        rule = (el.findtext("category") or "?").strip().strip("'")
        m = re.search(r"\(\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)", el.findtext("values/value") or "")
        region = "location not readable"
        if m:
            x, y = float(m.group(1)), float(m.group(2))
            region = "outside the macros"
            for inst, x0, y0, x1, y1 in boxes:
                if x0 <= x <= x1 and y0 <= y <= y1:
                    region = "inside " + inst
            example.setdefault((rule, region), "(%.1f, %.1f)" % (x, y))
            if len(samples.setdefault((rule, region), [])) < 25:
                samples[(rule, region)].append((x, y))
        count[(rule, region)] += 1
        el.clear()

print()
print("%-20s %6s  %-26s %-20s %s" % ("rule", "count", "where", "example x,y (um)", "meaning"))
for (rule, region), n in sorted(count.items(), key=lambda kv: -kv[1]):
    print("%-20s %6d  %-26s %-20s %s" % (rule, n, region, example.get((rule, region), "-"), desc.get(rule, "")))

def layer_of(rule):
    m = re.match(r"m([1-5])\.", rule)
    return "met" + m.group(1) if m else "li1" if rule.startswith("li.") else None

want = {}
for key, pts in samples.items():
    if layer_of(key[0]):
        want.setdefault(layer_of(key[0]), []).extend((key, x, y) for x, y in pts)

# the chip DEF holds only chip-level wires; the inside of a macro is not in it
hits, longest, ends = {}, {}, {}
dbu, sec, net, conns = 1000.0, None, None, []
for line in (open(R + "/final/def/chip_top.def") if want else []):
    s = line.strip()
    if s.startswith("UNITS DISTANCE MICRONS"):
        dbu = float(s.split()[3])
    if s.startswith(("NETS ", "SPECIALNETS ")):
        sec = s.split()[0]
    elif s.startswith("END "):
        sec = None
    if not sec:
        continue
    if s.startswith("- "):
        net, conns = s.split()[1], []
    m = re.search(r"(?:ROUTED|NEW|FIXED|COVER)\s+(\S+)(?:\s+(\d+)\s)?", s)
    pts, prev = [], None
    for a, b in re.findall(r"\(\s*(\S+)\s+(\S+)(?:\s+\S+)?\s*\)", s):
        if not re.match(r"-?\d+$|\*$", a):
            conns.append((a, b))
        elif m:
            prev = (prev[0] if a == "*" else int(a) / dbu, prev[1] if b == "*" else int(b) / dbu)
            pts.append(prev)
    if not m or m.group(1) not in want:
        continue
    tol = 1.5 + (int(m.group(2)) / dbu / 2 if m.group(2) else 0)
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        for key, px, py in want[m.group(1)]:
            if min(x0, x1) - tol <= px <= max(x0, x1) + tol and min(y0, y1) - tol <= py <= max(y0, y1) + tol:
                k = (key, sec, net)
                hits.setdefault(k, set()).add((px, py))
                longest[k] = max(longest.get(k, (-1,)), (abs(x1 - x0) + abs(y1 - y0), x0, y0, x1, y1))
                ends[k] = conns

if want:
    print()
    print("Chip-level wires at the errors (same layer as the rule; up to 25 errors sampled per row):")
macros = set(b[0] for b in boxes)
for key in sorted(samples, key=lambda k: -count[k]):
    layer = layer_of(key[0])
    if not layer:
        continue
    found = sorted((k for k in hits if k[0] == key), key=lambda k: -len(hits[k]))[:3]
    if not found:
        print("  %s, %s: no chip-level wire on %s there" % (key[0], key[1], layer))
    for k in found:
        length, x0, y0, x1, y1 = longest[k]
        to = ["chip port " + b if a == "PIN" else a + "/" + b for a, b in ends[k] if a == "PIN" or a in macros]
        print("  %s, %s: %s %s on %s, (%.1f, %.1f) to (%.1f, %.1f), %.0f um, at %d of %d sampled errors%s" % (
            key[0], key[1], "power net" if k[1] == "SPECIALNETS" else "signal net", k[2], layer, x0, y0, x1, y1,
            length, len(hits[k]), len(samples[key]), "; connects " + ", ".join(to[:4]) if to else ""))
print()
if n_core:
    print("CASE 1 - your core macro itself has DRC errors (it was hardened with them in Lab 10).")
else:
    print("CASE 2 - your core macro is clean; these errors were created during chip assembly.")
