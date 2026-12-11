#!/usr/bin/env python3
"""Generate cache-study benchmarks for core_tb_bench.vhdl.

For each benchmark: write PowerPC (ppc64le) assembly, assemble it with clang's
integrated assembler, pull the raw .text bytes out of the ELF object (no linker
needed - the code is position independent and has no relocations), and write
  <name>.hex       one 64-bit doubleword per line (little-endian packing, as the TB expects)
  <name>.expected  the checksum the program must store to 0x2000 (low 31 bits)
plus manifest.txt listing everything.

Memory map (8 KB unified TB memory): code at 0x0000, data at DATA_BASE (0x0800),
magic store to 0x2000 ends the run.
"""
import os, struct, subprocess, sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "progs")
DATA_BASE = 0x0800
MASK31 = (1 << 31) - 1
EPILOGUE = """
    clrldi 3, 3, 33          # keep low 31 bits (TB compares 31 bits)
    li 5, 0x2000
    stw 3, 0(5)              # magic store -> TB reports cycles
spin:
    b spin
"""

def data_load(n, passes):
    """Init n doublewords, then read them `passes` times (D-cache working set = 8n bytes)."""
    asm = f"""
    .text
_start:
    li 5, {DATA_BASE}
    li 6, {n}
    mtctr 6
    mr 7, 5
    li 8, 0
init:
    std 8, 0(7)
    addi 8, 8, 3
    addi 7, 7, 8
    bdnz init
    li 3, 0
    li 9, {passes}
outer:
    li 6, {n}
    mtctr 6
    mr 7, 5
inner:
    ld 10, 0(7)
    add 3, 3, 10
    addi 7, 7, 8
    bdnz inner
    addi 9, 9, -1
    cmpdi 9, 0
    bne outer
""" + EPILOGUE
    exp = passes * 3 * n * (n - 1) // 2
    return asm, exp & MASK31

def insn_loop(unroll, iters):
    """Loop whose body is `unroll` straight-line insns (I-cache working set ~4*unroll bytes)."""
    asm = f"""
    .text
_start:
    li 3, 0
    li 9, {iters}
    mtctr 9
loop:
    .rept {unroll}
    addi 3, 3, 1
    .endr
    bdnz loop
""" + EPILOGUE
    return asm, (unroll * iters) & MASK31

def bubble(n):
    """Bubble sort n doublewords (descending -> ascending), checksum = sum a[i]*(i+1)."""
    asm = f"""
    .text
_start:
    li 5, {DATA_BASE}
    li 6, {n}
    mtctr 6
    mr 7, 5
    li 8, {7 * n}
init:
    std 8, 0(7)
    addi 8, 8, -7
    addi 7, 7, 8
    bdnz init
    li 11, {n - 1}
outer:
    mr 7, 5
    mtctr 11
inner:
    ld 8, 0(7)
    ld 10, 8(7)
    cmpd 8, 10
    ble noswap
    std 10, 0(7)
    std 8, 8(7)
noswap:
    addi 7, 7, 8
    bdnz inner
    addi 11, 11, -1
    cmpdi 11, 0
    bne outer
    li 3, 0
    li 12, 1
    mr 7, 5
    li 6, {n}
    mtctr 6
cs:
    ld 8, 0(7)
    mulld 8, 8, 12
    add 3, 3, 8
    addi 12, 12, 1
    addi 7, 7, 8
    bdnz cs
""" + EPILOGUE
    exp = sum(7 * k * k for k in range(1, n + 1))
    return asm, exp & MASK31

BENCHES = [
    # name,              kind,   builder,                   I-footprint / D-footprint note
    ("data_0768B",   "data",   lambda: data_load(96, 20),   "D working set 768 B (fits D16 and D32)"),
    ("data_1536B",   "data",   lambda: data_load(192, 20),  "D working set 1.5 KB (fits D32 only)"),
    ("data_3584B",   "data",   lambda: data_load(448, 10),  "D working set 3.5 KB (fits neither)"),
    ("insn_0768B",   "insn",   lambda: insn_loop(180, 40),  "loop body ~720 B (fits I16 and I32)"),
    ("insn_1536B",   "insn",   lambda: insn_loop(370, 40),  "loop body ~1.5 KB (fits I32 only)"),
    ("insn_3072B",   "insn",   lambda: insn_loop(750, 20),  "loop body ~3 KB (fits neither)"),
    ("sort_0768B",   "mixed",  lambda: bubble(96),          "bubble sort 96 dwords = 768 B data"),
    ("sort_1536B",   "mixed",  lambda: bubble(192),         "bubble sort 192 dwords = 1.5 KB data"),
]

def text_section(obj):
    d = open(obj, "rb").read()
    assert d[:4] == b"\x7fELF" and d[4] == 2 and d[5] == 1, "expected ELF64 little-endian"
    e_shoff, = struct.unpack_from("<Q", d, 0x28)
    e_shentsize, e_shnum, e_shstrndx = struct.unpack_from("<HHH", d, 0x3A)
    secs = []
    for i in range(e_shnum):
        nm, typ, flags, addr, off, size = struct.unpack_from("<IIQQQQ", d, e_shoff + i * e_shentsize)
        secs.append((nm, typ, off, size))
    stro = secs[e_shstrndx][2]
    def name(n):
        return d[stro + n: d.index(b"\0", stro + n)].decode()
    names = {name(s[0]): s for s in secs}
    for bad in (".rela.text", ".rel.text"):
        assert bad not in names, f"{obj}: has relocations ({bad}) - not position independent"
    _, _, off, size = names[".text"]
    return d[off: off + size]

def main():
    os.makedirs(OUT, exist_ok=True)
    man = []
    for name, kind, build, note in BENCHES:
        asm, exp = build()
        s = os.path.join(OUT, name + ".s"); o = os.path.join(OUT, name + ".o")
        open(s, "w").write(asm)
        subprocess.run(["clang", "--target=powerpc64le-linux-gnu", "-c", s, "-o", o], check=True)
        code = text_section(o)
        if len(code) % 8:
            code += b"\0" * (8 - len(code) % 8)
        assert len(code) <= DATA_BASE or kind == "insn", f"{name}: code overlaps data"
        assert len(code) < 0x2000, f"{name}: code too big"
        with open(os.path.join(OUT, name + ".hex"), "w") as f:
            for i in range(0, len(code), 8):
                f.write("%016X\n" % struct.unpack_from("<Q", code, i)[0])
        open(os.path.join(OUT, name + ".expected"), "w").write(str(exp) + "\n")
        man.append(f"{name:12s} {kind:5s} code={len(code):5d} B  expected={exp:11d}  {note}")
        print(man[-1])
    open(os.path.join(OUT, "manifest.txt"), "w").write("\n".join(man) + "\n")

if __name__ == "__main__":
    main()
