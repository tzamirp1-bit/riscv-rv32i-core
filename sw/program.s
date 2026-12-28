# Fibonacci sequence generator: computes first 10 numbers and stores in dmem
addi x1, x0, 0          # F(0) = 0
addi x2, x0, 1          # F(1) = 1
addi x3, x0, 0          # memory byte offset pointer
addi x4, x0, 10         # loop counter = 10 iterations
sw   x1, 0(x3)          # dmem[0] = 0
addi x3, x3, 4          # ptr += 4
sw   x2, 0(x3)          # dmem[1] = 1
addi x4, x4, -2         # remaining iterations = 8

fib_loop:
add  x5, x1, x2         # next = prev2 + prev1
addi x3, x3, 4          # ptr += 4
sw   x5, 0(x3)          # store F(n) to memory
add  x1, x2, x0         # prev2 = prev1
add  x2, x5, x0         # prev1 = next
addi x4, x4, -1         # counter--
bne  x4, x0, fib_loop   # repeat until counter == 0

lw   x6, 36(x0)         # load F(9) = 34 into x6 for Scoreboard verification
halt:
beq  x0, x0, halt