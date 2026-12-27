import riscv_pkg::*;

module control_unit (
    input  logic [XLEN-1:0] instr,
    input  logic            zero,
    output logic            pc_src,
    output result_src_e     result_src,
    output logic            mem_write,
    output alu_op_e         alu_op,
    output logic            alu_src_b,
    output logic            reg_write
);

    // Extract instruction sub-fields
    opcode_e    opcode;
    logic [2:0] funct3;
    logic       funct7_5; // Bit 30: distinguishes ADD vs. SUB (and SRL vs. SRA)
    logic       op_5;     // Bit 5: distinguishes R-Type (1) vs. I-Type (0)

    // Explicit static cast to avoid enum type-mismatch errors in QuestaSim
    assign opcode   = opcode_e'(instr[6:0]);
    assign funct3   = instr[14:12];
    assign funct7_5 = instr[30];
    assign op_5     = instr[5];

    // Internal signals between Main Decoder, ALU Decoder, and Branch/Jump logic
    logic [1:0] alu_op_mode;
    logic       branch;
    logic       jump;
    logic       branch_taken;

    // =========================================================================
    // 1. Main Decoder: Decodes opcode only to determine datapath routing
    // =========================================================================
    always_comb begin
        // Safe defaults at top of block prevent unintended latches and ensure
        // unrecognized instructions or NOPs never overwrite registers or memory
        reg_write   = 1'b0;
        alu_src_b   = 1'b0;
        mem_write   = 1'b0;
        result_src  = RESULT_ALU;
        branch      = 1'b0;
        jump        = 1'b0;
        alu_op_mode = 2'b00;

        unique case (opcode)
            OPCODE_R_TYPE: begin
                reg_write   = 1'b1;
                alu_src_b   = 1'b0;       // ALU input B comes from rs2
                result_src  = RESULT_ALU;
                alu_op_mode = 2'b10;      // Full decode via funct3 & funct7
            end

            OPCODE_I_TYPE: begin
                reg_write   = 1'b1;
                alu_src_b   = 1'b1;       // ALU input B comes from imm_out
                result_src  = RESULT_ALU;
                alu_op_mode = 2'b10;      // Decode via funct3 (e.g., ADDI)
            end

            OPCODE_LOAD: begin
                reg_write   = 1'b1;
                alu_src_b   = 1'b1;       // Address calculation: rs1 + imm_out
                result_src  = RESULT_MEM; // Write-back data comes from dmem
                alu_op_mode = 2'b00;      // Force ALU_ADD for address calculation
            end

            OPCODE_STORE: begin
                reg_write   = 1'b0;       // Never write to reg_file on SW (rd bits are part of imm)
                alu_src_b   = 1'b1;       // Address calculation: rs1 + imm_out
                mem_write   = 1'b1;       // Enable dmem write on posedge clk
                alu_op_mode = 2'b00;      // Force ALU_ADD for address calculation
            end

            OPCODE_BRANCH: begin
                reg_write   = 1'b0;
                alu_src_b   = 1'b0;       // Compare two registers: rs1 vs. rs2
                branch      = 1'b1;
                alu_op_mode = 2'b01;      // Force ALU_SUB to check equality via zero flag
            end

            OPCODE_LUI: begin
                reg_write   = 1'b1;
                result_src  = RESULT_IMM; // Bypass ALU and write imm_out directly to rd
            end

            OPCODE_JAL: begin
                reg_write   = 1'b1;
                result_src  = RESULT_PC4; // Save return address PC+4 into rd
                jump        = 1'b1;       // Unconditional jump to PC + imm_out
            end

            default: begin
                // Retain safe default control signals
            end
        endcase
    end

    // =========================================================================
    // 2. ALU Decoder: Translates Main Decoder mode into exact alu_op_e
    // =========================================================================
    always_comb begin
        unique case (alu_op_mode)
            2'b00:   alu_op = ALU_ADD; // Used by LW / SW
            2'b01:   alu_op = ALU_SUB; // Used by BEQ / BNE
            2'b10: begin
                unique case (funct3)
                    3'b000: begin
                        // Tricky case: ADD, SUB, and ADDI all share funct3 == 3'b000.
                        // In ADDI, bit 30 (funct7_5) is actually part of the negative immediate (imm[10]),
                        // so select ALU_SUB only when both op_5 == 1 (R-Type) and funct7_5 == 1.
                        if ({op_5, funct7_5} == 2'b11)
                            alu_op = ALU_SUB;
                        else
                            alu_op = ALU_ADD;
                    end
                    3'b010:  alu_op = ALU_SLT;
                    3'b110:  alu_op = ALU_OR;
                    3'b111:  alu_op = ALU_AND;
                    default: alu_op = ALU_ADD;
                endcase
            end
            default: alu_op = ALU_ADD;
        endcase
    end

    // =========================================================================
    // 3. Branch & Jump Logic: Selects between PC+4 and branch/jump target
    // =========================================================================
    // For BEQ, funct3[0] == 0 -> branch when zero == 1 (equal).
    // For BNE, funct3[0] == 1 -> branch when zero == 0 (not equal).
    assign branch_taken = branch & (funct3[0] ? ~zero : zero);
    assign pc_src       = jump | branch_taken;

endmodule