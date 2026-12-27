# Day 3 Full Single-Cycle RV32I Verification Program (RARS-compatible labels)
addi x1, x0, 5          # PC=0x00: x1 = 5
addi x2, x0, 10         # PC=0x04: x2 = 10
add  x3, x1, x2         # PC=0x08: x3 = 15
sub  x4, x2, x1         # PC=0x0C: x4 = 5
and  x5, x3, x2         # PC=0x10: x5 = 15 & 10 = 10
or   x6, x1, x2         # PC=0x14: x6 = 5 | 10 = 15
slt  x7, x1, x2         # PC=0x18: x7 = (5 < 10) = 1
lui  x8, 0x12345        # PC=0x1C: x8 = 0x12345000
sw   x3, 16(x0)         # PC=0x20: dmem[word 4] = 15
lw   x9, 16(x0)         # PC=0x24: x9 = 15
beq  x3, x9, skip1      # PC=0x28: taken -> jump to PC=0x30
addi x10, x0, 99        # PC=0x2C: skipped! (x10 must stay 0)
skip1:
bne  x1, x2, skip2      # PC=0x30: taken -> jump to PC=0x38
addi x11, x0, 88        # PC=0x34: skipped! (x11 must stay 0)
skip2:
jal  x12, after_jal     # PC=0x38: x12 = 0x3C, jump to PC=0x40
addi x13, x0, 77        # PC=0x3C: skipped! (x13 must stay 0)
after_jal:
addi x14, x0, 42        # PC=0x40: x14 = 42
halt:
beq  x0, x0, halt       # PC=0x44: halt loop (PC stays at 0x44)