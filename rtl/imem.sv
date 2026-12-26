import riscv_pkg::*;
// instraction memory module for storing instructions
module imem #(
    parameter int DEPTH = 64 // 64 words = 256 bytes
) (
    input  logic [XLEN-1:0] addr,
    output logic [XLEN-1:0] instr
);

    logic [XLEN-1:0] mem [0:DEPTH-1];

    initial begin
        for (int i = 0; i < DEPTH; i++) begin
            mem[i] = 32'h0000_0013; // NOP: addi x0, x0, 0
        end
        $readmemh("../sw/program.hex", mem);
    end

    // Word-aligned combinational read (drop byte-offset bits [1:0])
    assign instr = mem[addr[$clog2(DEPTH)+1 : 2]];

endmodule//Instruction Memory
