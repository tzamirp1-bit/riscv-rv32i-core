import riscv_pkg::*;
// constant creation based on the instruction type and opcode
module imm_gen (
    input  logic [XLEN-1:0] instr,
    output logic [XLEN-1:0] imm_out
);

    opcode_e opcode;
    assign opcode = opcode_e'(instr[6:0]); // Static Casting the opcode bits to the enum type

    always_comb begin
        unique case (opcode)
            // I-Type: ADDI, LW
            OPCODE_I_TYPE, // same format as OPCODE_LOAD
            OPCODE_LOAD: begin
                imm_out = {{20{instr[31]}}, instr[31:20]};
            end

            // S-Type: SW
            OPCODE_STORE: begin
                imm_out = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            end

            // B-Type: BEQ, BNE
            OPCODE_BRANCH: begin
                imm_out = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            end

            // U-Type: LUI
            OPCODE_LUI: begin
                imm_out = {instr[31:12], 12'b0};
            end

            // J-Type: JAL
            OPCODE_JAL: begin
                imm_out = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
            end

            default: begin
                imm_out = '0;
            end
        endcase
    end

endmodule