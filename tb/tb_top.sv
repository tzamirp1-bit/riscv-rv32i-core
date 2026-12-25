`timescale 1ns/1ps
import riscv_pkg::*;

module tb_top;
    logic            clk;
    logic            rst_n;
    logic [XLEN-1:0] debug_pc;

    // יצירת שעון בתדר 100MHz (מחזור של 10ns)
    initial clk = 0;
    always #5 clk = ~clk;

    // חיבור המעבד (DUT)
    cpu_top dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .debug_pc (debug_pc)
    );

    // תרחיש איפוס והרצה
    initial begin
        rst_n = 0;
        #20;
        rst_n = 1;
        #100;
        $display("Simulation finished successfully. Final PC = 0x%08h", debug_pc);
        $stop;
    end
endmodule