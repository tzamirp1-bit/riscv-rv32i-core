# Day 5 Hazard-Free Pipeline Test (covers all 12 core RV32I instructions)
addi x1, x0, 10         # 0x00: x1 = 10
addi x2, x0, 25         # 0x04: x2 = 25
lui  x3, 0x12345        # 0x08: x3 = 0x12345000
nop                     # 0x0c: wait for x1, x2 write-back

# 5 independent R-Type instructions filling all 5 pipeline stages concurrently
add  x4, x1, x2         # 0x10: x4 = 35
sub  x5, x2, x1         # 0x14: x5 = 15
and  x6, x1, x2         # 0x18: x6 = 8
or   x7, x1, x2         # 0x1c: x7 = 27
slt  x8, x1, x2         # 0x20: x8 = 1

sw   x4, 16(x0)         # 0x24: dmem[4] = 35
nop                     # 0x28
nop                     # 0x2c
lw   x9, 16(x0)         # 0x30: x9 = 35
nop                     # 0x34
nop                     # 0x38

beq  x4, x9, branch_ok  # 0x3c: taken -> 0x4c
nop                     # 0x40: branch shadow slot (cleared by Flush in Day 6)
nop                     # 0x44: branch shadow slot
addi x10, x0, 99        # 0x48: skipped!

branch_ok:
bne  x1, x2, bne_ok     # 0x4c: taken -> 0x5c
nop                     # 0x50: branch shadow slot
nop                     # 0x54: branch shadow slot
addi x11, x0, 88        # 0x58: skipped!

bne_ok:
jal  x12, jal_ok        # 0x5c: x12 = 0x60, jump -> 0x6c
nop                     # 0x60: jump shadow slot
nop                     # 0x64: jump shadow slot
addi x13, x0, 77        # 0x68: skipped!

jal_ok:
addi x14, x0, 42        # 0x6c: x14 = 42
halt:
beq  x0, x0, halt       # 0x70: infinite halt loop
nop                     # 0x74
nop                     # 0x78