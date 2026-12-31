`timescale 1ns/1ps
import riscv_pkg::*;

module tb_top;
    logic            clk;
    logic            rst_n;
    logic [XLEN-1:0] debug_pc;

    typedef struct {
        logic [XLEN-1:0] pc;
        logic [4:0]      rd;
        logic [XLEN-1:0] data;
    } wb_txn_t;

    wb_txn_t expected_q[$];
    int      checked_count;
    int      cycle_count;

    // 100MHz clock (10ns period)
    initial clk = 0;
    always #5 clk = ~clk;

    cpu_top dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .debug_pc (debug_pc)
    );

    task automatic load_golden_trace(string filename);
        int fd, scan_res;
        logic [31:0] f_pc, f_data;
        int          f_rd;
        wb_txn_t     txn;

        fd = $fopen(filename, "r");
        if (fd == 0) begin
            $fatal(1, "ERROR: Could not open golden trace file '%s'. Run golden_model.py first!", filename);
        end

        while (!$feof(fd)) begin
            scan_res = $fscanf(fd, "%h %h %h\n", f_pc, f_rd, f_data);
            if (scan_res == 3) begin
                txn.pc   = f_pc;
                txn.rd   = f_rd[4:0];
                txn.data = f_data;
                expected_q.push_back(txn);
            end
        end
        $fclose(fd);
        $display("[Scoreboard] Loaded %0d expected register-write transactions.", expected_q.size());
    endtask

    // =========================================================================
    // Monitor & Scoreboard: Sample retiring WB stage on posedge clk
    // =========================================================================
    always @(posedge clk) begin
        if (rst_n) begin
            cycle_count <= cycle_count + 1;

            if (dut.mem_wb.reg_write && (dut.mem_wb.rd != 5'd0)) begin
                wb_txn_t exp;

                if (expected_q.size() == 0) begin
                    $fatal(1, "FAIL [Cycle %0d | WB_PC=0x%08h]: Unexpected RTL write to x%0d = 0x%08h (trace already empty)",
                           cycle_count, dut.mem_wb.pc, dut.mem_wb.rd, dut.result_wb);
                end

                exp = expected_q.pop_front();

                if ((dut.mem_wb.pc !== exp.pc) || (dut.mem_wb.rd !== exp.rd) || (dut.result_wb !== exp.data)) begin
                    $fatal(1, "FAIL [Txn #%0d | Cycle %0d]:\n  Expected: PC=0x%08h, x%0d = 0x%08h\n  Actual:   PC=0x%08h, x%0d = 0x%08h",
                           checked_count + 1, cycle_count,
                           exp.pc, exp.rd, exp.data,
                           dut.mem_wb.pc, dut.mem_wb.rd, dut.result_wb);
                end

                checked_count <= checked_count + 1;
            end
        end
    end

    // =========================================================================
    // Main Simulation Control & Completion Check
    // =========================================================================
    initial begin
        $display("=================================================================");
        $display("=== Day 5 Pipelined Verification (5-Stage RV32I + Scoreboard) ===");
        $display("=================================================================");

        checked_count = 0;
        cycle_count   = 0;
        load_golden_trace("golden_trace.txt");

        rst_n = 0;
        #12 rst_n = 1;

        fork
            begin
                wait (expected_q.size() == 0);
                repeat (4) @(posedge clk);
                #1;
                $display("[PASS] All %0d pipelined register writes matched Golden Model! Retiring PC = 0x%08h",
                         checked_count, debug_pc);
                $display("=================================================================");
                #10 $stop;
            end
            begin
                repeat (500) @(posedge clk);
                $fatal(1, "FAIL [Timeout]: Simulation timed out with %0d unchecked transactions remaining!",
                       expected_q.size());
            end
        join_any
        disable fork;
    end
endmodule