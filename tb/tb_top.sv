`timescale 1ns/1ps
import riscv_pkg::*;

module tb_top;
    logic            clk;
    logic            rst_n;
    logic [XLEN-1:0] debug_pc;

    // 100MHz clock (10ns period)
    initial clk = 0;
    always #5 clk = ~clk;

    cpu_top dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .debug_pc (debug_pc)
    );

    initial begin
        $display("=================================================================");
        $display("=== Starting Day 3 Full Single-Cycle RV32I CPU Verification   ===");
        $display("=================================================================");

        rst_n = 0;
        // Release reset between clock edges to avoid simulation race conditions
        #12 rst_n = 1;

        // Run 16 clock cycles (14 executed instructions + 2 cycles in halt loop)
        repeat (16) @(posedge clk);
        #1;

        // Verify final register, memory, and PC state via hierarchical references
        assert (debug_pc === 32'h0000_0044)
            else $fatal(1, "FAIL [PC]: Expected 0x44, got 0x%08h", debug_pc);

        assert (dut.u_reg_file.regs[1]  === 32'd5)          else $fatal(1, "FAIL [ADDI x1]");
        assert (dut.u_reg_file.regs[2]  === 32'd10)         else $fatal(1, "FAIL [ADDI x2]");
        assert (dut.u_reg_file.regs[3]  === 32'd15)         else $fatal(1, "FAIL [ADD x3]");
        assert (dut.u_reg_file.regs[4]  === 32'd5)          else $fatal(1, "FAIL [SUB x4]");
        assert (dut.u_reg_file.regs[5]  === 32'd10)         else $fatal(1, "FAIL [AND x5]");
        assert (dut.u_reg_file.regs[6]  === 32'd15)         else $fatal(1, "FAIL [OR x6]");
        assert (dut.u_reg_file.regs[7]  === 32'd1)          else $fatal(1, "FAIL [SLT x7]");
        assert (dut.u_reg_file.regs[8]  === 32'h1234_5000)  else $fatal(1, "FAIL [LUI x8]");
        assert (dut.u_dmem.mem[4]       === 32'd15)         else $fatal(1, "FAIL [SW dmem[4]]");
        assert (dut.u_reg_file.regs[9]  === 32'd15)         else $fatal(1, "FAIL [LW x9]");
        assert (dut.u_reg_file.regs[10] === 32'd0)          else $fatal(1, "FAIL [BEQ flush x10]");
        assert (dut.u_reg_file.regs[11] === 32'd0)          else $fatal(1, "FAIL [BNE flush x11]");
        assert (dut.u_reg_file.regs[12] === 32'h0000_003C)  else $fatal(1, "FAIL [JAL link x12]");
        assert (dut.u_reg_file.regs[13] === 32'd0)          else $fatal(1, "FAIL [JAL skip x13]");
        assert (dut.u_reg_file.regs[14] === 32'd42)         else $fatal(1, "FAIL [Post-JAL x14]");

        $display("[PASS] All 12 RV32I instructions verified! Final PC = 0x%08h", debug_pc);
        $display("=================================================================");
        #20 $stop;
    end
endmodule