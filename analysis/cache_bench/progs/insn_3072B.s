
    .text
_start:
    li 3, 0
    li 9, 20
    mtctr 9
loop:
    .rept 750
    addi 3, 3, 1
    .endr
    bdnz loop

    clrldi 3, 3, 33          # keep low 31 bits (TB compares 31 bits)
    li 5, 0x2000
    stw 3, 0(5)              # magic store -> TB reports cycles
spin:
    b spin
