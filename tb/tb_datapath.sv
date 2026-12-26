`timescale 1ns/1ps
import riscv_pkg::*;

module tb_datapath;

    // Clock, Reset & Waveform Stage Marker
    logic        clk;
    logic        rst_n;
    int unsigned test_id;

    // PC & Instruction Memory signals
    logic [XLEN-1:0] pc_next, pc_curr, imem_instr;

    // Register File signals
    logic            rf_we;
    logic [4:0]      rs1_addr, rs2_addr, rd_addr;
    logic [XLEN-1:0] rd_data, rs1_data, rs2_data;

    // ALU signals
    logic [XLEN-1:0] alu_a, alu_b, alu_result;
    alu_op_e         alu_op;
    logic            alu_zero;

    // Immediate Generator signals
    logic [XLEN-1:0] imm_instr, imm_out;

    // Data Memory signals
    logic            dmem_we;
    logic [XLEN-1:0] dmem_addr, dmem_wd, dmem_rd;

    // Instantiate all 6 Day 2 Datapath Modules
    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .pc_next (pc_next),
        .pc      (pc_curr)
    );

    imem u_imem (
        .addr  (pc_curr),
        .instr (imem_instr)
    );

    reg_file u_reg_file (
        .clk      (clk),
        .rst_n    (rst_n),
        .we       (rf_we),
        .rs1_addr (rs1_addr),
        .rs2_addr (rs2_addr),
        .rd_addr  (rd_addr),
        .rd_data  (rd_data),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    alu u_alu (
        .a      (alu_a),
        .b      (alu_b),
        .alu_op (alu_op),
        .result (alu_result),
        .zero   (alu_zero)
    );

    imm_gen u_imm_gen (
        .instr   (imm_instr),
        .imm_out (imm_out)
    );

    dmem u_dmem (
        .clk  (clk),
        .we   (dmem_we),
        .addr (dmem_addr),
        .wd   (dmem_wd),
        .rd   (dmem_rd)
    );

    // 100MHz Clock (10ns period: posedge at 5, 15, 25... negedge at 10, 20, 30...)
    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        $display("=================================================================");
        $display("=== Starting Day 2 Comprehensive Datapath & Edge-Case Tests   ===");
        $display("=================================================================");

        test_id   = 0;
        rst_n     = 0;
        pc_next   = 32'd0;
        rf_we     = 0;
        rs1_addr  = 0;
        rs2_addr  = 0;
        rd_addr   = 0;
        rd_data   = 0;
        alu_a     = 0;
        alu_b     = 0;
        alu_op    = ALU_ADD;
        imm_instr = 0;
        dmem_we   = 0;
        dmem_addr = 0;
        dmem_wd   = 0;

        // Release reset cleanly between clock edges (t = 12ns)
        #12 rst_n = 1;

        // =====================================================================
        // TEST 1: PC & Instruction Memory (program.hex, NOP padding, alignment, async reset)
        // =====================================================================
        test_id = 1;
        #1;
        assert (pc_curr === 32'd0 && imem_instr === 32'h00500093) // === checks for X's- undefined and Z's high resistance
            else $fatal(1, "FAIL [PC=0]: Expected 00500093, got %h", imem_instr);

        @(negedge clk);
        pc_next = 32'd4;
        @(posedge clk);
        #1;
        assert (pc_curr === 32'd4 && imem_instr === 32'h00a00113)
            else $fatal(1, "FAIL [PC=4]: Expected 00a00113, got %h", imem_instr);

        @(negedge clk);
        pc_next = 32'd8;
        @(posedge clk);
        #1;
        assert (pc_curr === 32'd8 && imem_instr === 32'h002081b3)
            else $fatal(1, "FAIL [PC=8]: Expected 002081b3, got %h", imem_instr);

        // Edge Case 1A: Beyond program.hex -> must return NOP (32'h00000013), not X
        @(negedge clk);
        pc_next = 32'd12;
        @(posedge clk);
        #1;
        assert (pc_curr === 32'd12 && imem_instr === 32'h00000013)
            else $fatal(1, "FAIL [PC=12 NOP]: Expected 00000013, got %h", imem_instr);

        // Edge Case 1B: Unaligned byte address (addr = 6 -> word index 1 -> PC=4 instr)
        @(negedge clk);
        pc_next = 32'd6;
        @(posedge clk);
        #1;
        assert (imem_instr === 32'h00a00113)
            else $fatal(1, "FAIL [Word Alignment]: addr=6 should fetch word 1 (00a00113), got %h", imem_instr);

        // Edge Case 1C: Mid-cycle asynchronous reset (t = 58ns, before posedge clk at 65ns)
        #3 rst_n = 0;
        #1;
        assert (pc_curr === 32'd0)
            else $fatal(1, "FAIL [Async Reset]: PC did not reset immediately!");
        #3 rst_n = 1;
        pc_next = 32'd0;
        $display("[PASS] Test 1 (pc & imem): Sequential fetch, NOP padding, word alignment, and async reset.");

        // =====================================================================
        // TEST 2: Register File (x0 hardwired zero, we=0 block, x31 dual-read, async reset)
        // =====================================================================
        test_id = 2;

        // Edge Case 2A: Attempt write to x0
        @(negedge clk);
        rf_we   = 1;
        rd_addr = 5'd0;
        rd_data = 32'hDEAD_BFFF;
        @(posedge clk);
        #1;
        rs1_addr = 5'd0;
        #1;
        assert (rs1_data === 32'd0) else $fatal(1, "FAIL [x0]: x0 was overwritten!");

        // Write x1 = 5, x2 = 10, x31 = 32'hA5A5_5A5A
        @(negedge clk);
        rd_addr = 5'd1;
        rd_data = 32'd5;
        @(posedge clk);

        @(negedge clk);
        rd_addr = 5'd2;
        rd_data = 32'd10;
        @(posedge clk);

        @(negedge clk);
        rd_addr = 5'd31;
        rd_data = 32'hA5A5_5A5A;
        @(posedge clk);

        // Edge Case 2B: Write-Enable disabled (rf_we = 0) must not modify x5
        @(negedge clk);
        rf_we   = 0;
        rd_addr = 5'd5;
        rd_data = 32'h1234_5678;
        @(posedge clk);
        #1;

        // Simultaneous dual-port reads
        rs1_addr = 5'd1;
        rs2_addr = 5'd2;
        #1;
        assert (rs1_data === 32'd5 && rs2_data === 32'd10)
            else $fatal(1, "FAIL [reg_file x1/x2]: Got rs1=%0d, rs2=%0d", rs1_data, rs2_data);

        rs1_addr = 5'd31;
        rs2_addr = 5'd5;
        #1;
        assert (rs1_data === 32'hA5A5_5A5A && rs2_data === 32'd0)
            else $fatal(1, "FAIL [reg_file x31/x5]: Got rs1=%h, rs2=%h", rs1_data, rs2_data);
        $display("[PASS] Test 2 (reg_file): x0 lock, we=0 gating, x31 boundary, and dual-port read.");

        // // =====================================================================
        // // TEST 3: ALU (ADD, overflow wrap+zero, SUB, AND, OR, SLT signed edge cases)
        // // =====================================================================
        // test_id = 3;

        // // Normal ADD: 5 + 10 = 15
        // alu_a  = 32'd5;
        // alu_b  = 32'd10;
        // alu_op = ALU_ADD;
        // #5;
        // assert (alu_result === 32'd15 && alu_zero === 1'b0)
        //     else $fatal(1, "FAIL [ALU_ADD]: Expected 15");

        // // Edge Case 3A: 32-bit overflow wrap-around (0xFFFF_FFFF + 1 = 0 -> zero=1)
        // alu_a  = 32'hFFFF_FFFF;
        // alu_b  = 32'd1;
        // alu_op = ALU_ADD;
        // #5;
        // assert (alu_result === 32'd0 && alu_zero === 1'b1)
        //     else $fatal(1, "FAIL [ALU_ADD Overflow]: Expected 0 with zero=1");

        // // SUB equal -> zero = 1
        // alu_a  = 32'd42;
        // alu_b  = 32'd42;
        // alu_op = ALU_SUB;
        // #5;
        // assert (alu_result === 32'd0 && alu_zero === 1'b1)
        //     else $fatal(1, "FAIL [ALU_SUB Zero]: Expected 0 with zero=1");

        // // AND & OR
        // alu_a  = 32'hF0F0_AA55;
        // alu_b  = 32'h0FF0_0F0F;
        // alu_op = ALU_AND;
        // #5;
        // assert (alu_result === 32'h00F0_0A05 && alu_zero === 1'b0)
        //     else $fatal(1, "FAIL [ALU_AND]");

        // alu_op = ALU_OR;
        // #5;
        // assert (alu_result === 32'hFFF0_AF5F)
        //     else $fatal(1, "FAIL [ALU_OR]");

        // // Edge Case 3B: ALU_SLT signed comparisons (-5 < 3, 3 < -5, -10 < -2, -7 < -7, INT_MIN < INT_MAX)
        // alu_a  = -32'sd5;
        // alu_b  = 32'sd3;
        // alu_op = ALU_SLT;
        // #5;
        // assert (alu_result === 32'd1) else $fatal(1, "FAIL [ALU_SLT -5 < 3]");

        // alu_a  = 32'sd3;
        // alu_b  = -32'sd5;
        // #5;
        // assert (alu_result === 32'd0) else $fatal(1, "FAIL [ALU_SLT 3 < -5]");

        // alu_a  = -32'sd10;
        // alu_b  = -32'sd2;
        // #5;
        // assert (alu_result === 32'd1) else $fatal(1, "FAIL [ALU_SLT -10 < -2]");

        // alu_a  = -32'sd7;
        // alu_b  = -32'sd7;
        // #5;
        // assert (alu_result === 32'd0 && alu_zero === 1'b1) else $fatal(1, "FAIL [ALU_SLT -7 < -7]");

        // alu_a  = 32'h8000_0000; // -2,147,483,648 (INT_MIN)
        // alu_b  = 32'h7FFF_FFFF; // +2,147,483,647 (INT_MAX)
        // #5;
        // assert (alu_result === 32'd1) else $fatal(1, "FAIL [ALU_SLT INT_MIN < INT_MAX]");
        // $display("[PASS] Test 3 (alu): ADD, overflow zero-flag, SUB, AND, OR, and signed SLT boundaries.");

        // // =====================================================================
        // // TEST 4: Immediate Generator (I, S, B, U, J +/- and bit-scrambling boundaries)
        // // =====================================================================
        // test_id = 4;

        // // I-Type: +5, -1, +2047 (max), -2048 (min)
        // imm_instr = 32'h00500093; #5; // addi x1, x0, 5
        // assert (imm_out === 32'd5) else $fatal(1, "FAIL [imm I +5]");

        // imm_instr = 32'hfff00093; #5; // addi x1, x0, -1
        // assert ($signed(imm_out) === -32'sd1) else $fatal(1, "FAIL [imm I -1]");

        // imm_instr = 32'h7ff00093; #5; // addi x1, x0, 2047
        // assert (imm_out === 32'd2047) else $fatal(1, "FAIL [imm I +2047]");

        // imm_instr = 32'h80000093; #5; // addi x1, x0, -2048
        // assert ($signed(imm_out) === -32'sd2048) else $fatal(1, "FAIL [imm I -2048]");

        // // S-Type: +8 and -16
        // imm_instr = 32'h0020a423; #5; // sw x2, 8(x1)
        // assert (imm_out === 32'd8) else $fatal(1, "FAIL [imm S +8]");

        // imm_instr = 32'hfe20a823; #5; // sw x2, -16(x1)
        // assert ($signed(imm_out) === -32'sd16) else $fatal(1, "FAIL [imm S -16]");

        // // B-Type: +12, -8, and +2048 (tests instr[7] -> imm[11] bit unscrambling)
        // imm_instr = 32'h00208663; #5; // beq x1, x2, 12
        // assert (imm_out === 32'd12) else $fatal(1, "FAIL [imm B +12]");

        // imm_instr = 32'hfe209ce3; #5; // bne x1, x2, -8
        // assert ($signed(imm_out) === -32'sd8) else $fatal(1, "FAIL [imm B -8]");

        // imm_instr = 32'h002080e3; #5; // beq x1, x2, 2048
        // assert (imm_out === 32'd2048) else $fatal(1, "FAIL [imm B +2048 bit-11]");

        // // U-Type: 0x12345 and 0xFFFFF
        // imm_instr = 32'h123450b7; #5; // lui x1, 0x12345
        // assert (imm_out === 32'h1234_5000) else $fatal(1, "FAIL [imm U 0x12345]");

        // imm_instr = 32'hfffff0b7; #5; // lui x1, 0xFFFFF
        // assert (imm_out === 32'hFFFF_F000) else $fatal(1, "FAIL [imm U 0xFFFFF]");

        // // J-Type: +16, -12, and +2048 (tests instr[20] -> imm[11] bit unscrambling)
        // imm_instr = 32'h010000ef; #5; // jal x1, 16
        // assert (imm_out === 32'd16) else $fatal(1, "FAIL [imm J +16]");

        // imm_instr = 32'hff5ff0ef; #5; // jal x1, -12
        // assert ($signed(imm_out) === -32'sd12) else $fatal(1, "FAIL [imm J -12]");

        // imm_instr = 32'h001000ef; #5; // jal x1, 2048
        // assert (imm_out === 32'd2048) else $fatal(1, "FAIL [imm J +2048 bit-11]");

        // // R-Type default -> 0
        // imm_instr = 32'h002081b3; #5; // add x3, x1, x2
        // assert (imm_out === 32'd0) else $fatal(1, "FAIL [imm R-Type default]");
        // $display("[PASS] Test 4 (imm_gen): All 5 formats (+/-), boundaries, and bit-unscrambling.");

        // // =====================================================================
        // // TEST 5: Data Memory (we=0 gating, word 4 write/read, top word 63 boundary)
        // // =====================================================================
        // test_id = 5;

        // // Edge Case 5A: Write-Enable disabled (dmem_we = 0) must not write
        // @(negedge clk);
        // dmem_we   = 0;
        // dmem_addr = 32'd16;
        // dmem_wd   = 32'hBAD0_F00D;
        // @(posedge clk);
        // #1;
        // assert (dmem_rd === 32'd0) else $fatal(1, "FAIL [dmem we=0]: Wrote when we=0!");

        // // Write 32'hCAFE_BABE to byte address 16 (word 4)
        // @(negedge clk);
        // dmem_we   = 1;
        // dmem_addr = 32'd16;
        // dmem_wd   = 32'hCAFE_BABE;
        // @(posedge clk);
        // #1;
        // dmem_we   = 0;
        // #1;
        // assert (dmem_rd === 32'hCAFE_BABE) else $fatal(1, "FAIL [dmem addr=16]");

        // // Edge Case 5B: Write to last word in memory (byte address 252 = word 63)
        // @(negedge clk);
        // dmem_we   = 1;
        // dmem_addr = 32'd252;
        // dmem_wd   = 32'h1357_9BDF;
        // @(posedge clk);
        // #1;
        // dmem_we   = 0;
        // #1;
        // assert (dmem_rd === 32'h1357_9BDF) else $fatal(1, "FAIL [dmem addr=252]");

        // // Verify addr=16 was not overwritten by addr=252
        // dmem_addr = 32'd16;
        // #1;
        // assert (dmem_rd === 32'hCAFE_BABE) else $fatal(1, "FAIL [dmem aliasing between 16 and 252]");
        // $display("[PASS] Test 5 (dmem): we=0 gating, combinational read, and top-address boundary.");

        // test_id = 99;
        // $display("=================================================================");
        // $display("=== ALL DAY 2 DATAPATH & EDGE-CASE TESTS PASSED (0 ERRORS)    ===");
        // $display("=================================================================");
        #20 $stop;
    end

endmodule