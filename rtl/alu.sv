import riscv_pkg::*;

module alu (
    input  logic [XLEN-1:0] a,
    input  logic [XLEN-1:0] b,
    input  alu_op_e         alu_op, // alu_op_e is the data type defined in riscv_pkg.sv
    output logic [XLEN-1:0] result,
    output logic            zero
);

    always_comb begin
        unique case (alu_op)
            ALU_ADD: result = a + b;
            ALU_SUB: result = a - b;
            ALU_AND: result = a & b;
            ALU_OR:  result = a | b;
            ALU_SLT: result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            default: result = '0;
        endcase
    end

    assign zero = (result == '0);

endmodule