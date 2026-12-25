package riscv_pkg;
    parameter int XLEN = 32;

    // RV32I Opcodes
    typedef enum logic [6:0] {
        OPCODE_R_TYPE = 7'b0110011, // ADD, SUB, AND, OR, SLT
        OPCODE_I_TYPE = 7'b0010011, // ADDI
        OPCODE_LOAD   = 7'b0000011, // LW
        OPCODE_STORE  = 7'b0100011, // SW
        OPCODE_BRANCH = 7'b1100011, // BEQ, BNE
        OPCODE_LUI    = 7'b0110111, // LUI
        OPCODE_JAL    = 7'b1101111  // JAL
    } opcode_e;

    // ALU Operations
    typedef enum logic [3:0] {
        ALU_ADD = 4'b0000,
        ALU_SUB = 4'b0001,
        ALU_AND = 4'b0010,
        ALU_OR  = 4'b0011,
        ALU_SLT = 4'b0100
    } alu_op_e;
endpackage