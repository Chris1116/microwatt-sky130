
    .text
_start:
    li 5, 2048
    li 6, 192
    mtctr 6
    mr 7, 5
    li 8, 0
init:
    std 8, 0(7)
    addi 8, 8, 3
    addi 7, 7, 8
    bdnz init
    li 3, 0
    li 9, 20
outer:
    li 6, 192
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

    clrldi 3, 3, 33          # keep low 31 bits (TB compares 31 bits)
    li 5, 0x2000
    stw 3, 0(5)              # magic store -> TB reports cycles
spin:
    b spin
