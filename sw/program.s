# Day 6 Hazard Verification Program (Dense RV32I - No NOP Padding)
# Tests: Forward A only, Forward B only, Both A+B, Double Hazard,
#        SW Forwarding, Load-Use Stall, Branch Loop Flush, and JAL Flush.

main:
    addi x10, x0, 0         # x10 = 0 (base address for data memory)
    addi x2,  x0, 5         # x2  = 5 (older value stored in reg_file)
    addi x1,  x0, 10        # x1  = 10

    # 1. Only forward_a_ex = 2'b10 (ADDI uses rs1=x1 from EX/MEM, immediate for B)
    addi x3,  x1, 4         # x3  = 10 + 4 = 14

    # 2. Only forward_b_ex = 2'b10 (rs1=x2 is old in reg_file, rs2=x3 is in EX/MEM)
    sub  x4,  x2, x3        # x4  = 5 - 14 = -9 (0xFFFFFFF7)

    # 3. Both forward_a_ex = 2'b10 AND forward_b_ex = 2'b10
    add  x5,  x4, x4        # x5  = -9 + (-9) = -18 (0xFFFFFFEE)

    # 4. Double Data Hazard (EX/MEM priority 2'b10 over MEM/WB 2'b01)
    addi x6,  x0, 1         # x6  = 1
    addi x6,  x6, 2         # x6  = 3 (forward_a_ex = 2'b10)
    add  x7,  x6, x2        # x7  = 3 + 5 = 8 (must pick 3 from MEM, not 1 from WB)

    # 5. Store (SW) Forwarding -> Only forward_b_ex = 2'b10 (store data x7)
    sw   x7,  0(x10)        # dmem[0] = 8

    # 6. Load-Use Stall (1-cycle stall + NOP bubble) followed by MEM/WB forward
    lw   x8,  0(x10)        # x8  = 8 (loads from dmem[0])
    addi x9,  x8, 12        # Stalls 1 cycle, then forward_a_ex = 2'b01 -> x9 = 20

    # 7. Branch Loop (EX/MEM forward into BNE + Control Hazard Flush when taken)
    addi x11, x0, 2         # loop counter = 2
    addi x12, x0, 0         # accumulator  = 0

loop:
    add  x12, x12, x9       # Iteration 1: x12 = 20; Iteration 2: x12 = 40
    addi x11, x11, -1       # Decrement counter
    bne  x11, x0, loop      # Taken on iter 1 (flushes next 2 fetched instructions)

    sw   x12, 4(x10)        # dmem[1] = 40 (0x28)

    # 8. Unconditional Jump (JAL) + Control Hazard Flush
    jal  x13, done          # x13 = 0x4C (return PC+4), flushes shadow instruction
    addi x14, x0, 99        # Shadow instruction: MUST BE FLUSHED (x14 stays 0)

done:
    beq  x0,  x0, done      # Halt loop for golden_model.py