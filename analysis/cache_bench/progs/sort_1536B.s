
    .text
_start:
    li 5, 2048
    li 6, 192
    mtctr 6
    mr 7, 5
    li 8, 1344
init:
    std 8, 0(7)
    addi 8, 8, -7
    addi 7, 7, 8
    bdnz init
    li 11, 191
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
    li 6, 192
    mtctr 6
cs:
    ld 8, 0(7)
    mulld 8, 8, 12
    add 3, 3, 8
    addi 12, 12, 1
    addi 7, 7, 8
    bdnz cs

    clrldi 3, 3, 33          # keep low 31 bits (TB compares 31 bits)
    li 5, 0x2000
    stw 3, 0(5)              # magic store -> TB reports cycles
spin:
    b spin
