import riscv_pkg::*;

module dmem #(
    parameter int DEPTH = 64 // 64 words = 256 bytes
) (
    input  logic            clk,
    input  logic            we,
    input  logic [XLEN-1:0] addr,
    input  logic [XLEN-1:0] wd,
    output logic [XLEN-1:0] rd
);

    logic [XLEN-1:0] mem [0:DEPTH-1];

    // Zero-initialize memory for clean simulation
    initial begin
        for (int i = 0; i < DEPTH; i++) begin
            mem[i] = '0;
        end
    end

    // Synchronous write (SW)
    always @(posedge clk) begin
        if (we) begin
            mem[addr[$clog2(DEPTH)+1 : 2]] <= wd;
        end
    end

    // Asynchronous (combinational) read (LW)
    assign rd = mem[addr[$clog2(DEPTH)+1 : 2]];

endmodule