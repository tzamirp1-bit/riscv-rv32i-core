import riscv_pkg::*;

module cpu_top (
    input  logic            clk,
    input  logic            rst_n,
    output logic [XLEN-1:0] debug_pc
);
    logic [XLEN-1:0] imem [0:63]; // זיכרון פקודות זמני לבדיקת טעינה

    initial begin
        $readmemh("../sw/program.hex", imem);
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            debug_pc <= '0;
        else
            debug_pc <= debug_pc + 32'd4;
    end
endmodule