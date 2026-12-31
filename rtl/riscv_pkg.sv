package riscv_pkg;

    parameter int XLEN = 32;

    typedef enum logic [6:0] {
        OPCODE_R_TYPE = 7'b0110011,
        OPCODE_I_TYPE = 7'b0010011,
        OPCODE_LOAD   = 7'b0000011,
        OPCODE_STORE  = 7'b0100011,
        OPCODE_BRANCH = 7'b1100011,
        OPCODE_LUI    = 7'b0110111,
        OPCODE_JAL    = 7'b1101111
    } opcode_e;

    typedef enum logic [3:0] {
        ALU_ADD = 4'b0000,
        ALU_SUB = 4'b0001,
        ALU_AND = 4'b0010,
        ALU_OR  = 4'b0011,
        ALU_SLT = 4'b0100
    } alu_op_e;

    typedef enum logic [1:0] {
        RESULT_ALU = 2'b00,
        RESULT_MEM = 2'b01,
        RESULT_PC4 = 2'b10,
        RESULT_IMM = 2'b11
    } result_src_e;

    // =========================================================================
    // 5-Stage Pipeline Register Definitions (IF/ID, ID/EX, EX/MEM, MEM/WB)
    // =========================================================================

    typedef struct packed {
        logic [XLEN-1:0] instr;
        logic [XLEN-1:0] pc;
        logic [XLEN-1:0] pc_plus4;
        logic            valid;
    } if_id_reg_t;

    typedef struct packed {
        // Control signals (WB)
        logic            reg_write;
        result_src_e     result_src;
        // Control signals (MEM)
        logic            mem_write;
        // Control signals (EX)
        logic            jump;
        logic            branch;
        logic            branch_ne;
        alu_op_e         alu_op;
        logic            alu_src_b;
        // Data and register addresses
        logic [XLEN-1:0] rs1_data;
        logic [XLEN-1:0] rs2_data;
        logic [XLEN-1:0] imm;
        logic [4:0]      rs1;
        logic [4:0]      rs2;
        logic [4:0]      rd;
        logic [XLEN-1:0] pc;
        logic [XLEN-1:0] pc_plus4;
        logic            valid;
    } id_ex_reg_t;

    typedef struct packed {
        // Control signals (WB)
        logic            reg_write;
        result_src_e     result_src;
        // Control signals (MEM)
        logic            mem_write;
        // Data and destination
        logic [XLEN-1:0] alu_result;
        logic [XLEN-1:0] write_data;
        logic [XLEN-1:0] imm;
        logic [4:0]      rd;
        logic [XLEN-1:0] pc;
        logic [XLEN-1:0] pc_plus4;
        logic            valid;
    } ex_mem_reg_t;

    typedef struct packed {
        // Control signals (WB)
        logic            reg_write;
        result_src_e     result_src;
        // Data and destination
        logic [XLEN-1:0] alu_result;
        logic [XLEN-1:0] read_data;
        logic [XLEN-1:0] imm;
        logic [4:0]      rd;
        logic [XLEN-1:0] pc;
        logic [XLEN-1:0] pc_plus4;
        logic            valid;
    } mem_wb_reg_t; // 4-th stage pipeline register (MEM/WB)

endpackage