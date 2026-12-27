import riscv_pkg::*;

module cpu_top (
    input  logic            clk,
    input  logic            rst_n,
    output logic [XLEN-1:0] debug_pc
);

    // Internal datapath interconnects
    logic [XLEN-1:0] pc_curr, pc_next, pc_plus4, pc_target;
    logic [XLEN-1:0] instr;
    logic [XLEN-1:0] imm_out;
    logic [XLEN-1:0] rs1_data, rs2_data;
    logic [XLEN-1:0] alu_b, alu_result;
    logic [XLEN-1:0] dmem_rd;
    logic [XLEN-1:0] result;

    // Control signals from control_unit
    logic        pc_src;
    result_src_e result_src;
    logic        mem_write;
    alu_op_e     alu_op;
    logic        alu_src_b;
    logic        reg_write;
    logic        alu_zero;

    // Expose current PC for testbench monitoring and waveform debugging
    assign debug_pc = pc_curr;

    // =========================================================================
    // Instruction Fetch & Program Counter Update
    // =========================================================================
    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .pc_next (pc_next),
        .pc      (pc_curr)
    );

    imem u_imem (
        .addr  (pc_curr),
        .instr (instr)
    );

    assign pc_plus4  = pc_curr + 32'd4;
    // Target address calculation is shared between BEQ/BNE and JAL because
    // imm_gen already unscrambles and left-shifts the PC-relative offset by 1 bit.
    assign pc_target = pc_curr + imm_out;
    assign pc_next   = pc_src ? pc_target : pc_plus4;

    // =========================================================================
    // Control Unit
    // =========================================================================
    control_unit u_control_unit (
        .instr      (instr),
        .zero       (alu_zero),
        .pc_src     (pc_src),
        .result_src (result_src),
        .mem_write  (mem_write),
        .alu_op     (alu_op),
        .alu_src_b  (alu_src_b),
        .reg_write  (reg_write)
    );

    // =========================================================================
    // Register File & Immediate Generator
    // =========================================================================
    reg_file u_reg_file (
        .clk      (clk),
        .rst_n    (rst_n),
        .we       (reg_write),
        .rs1_addr (instr[19:15]),
        .rs2_addr (instr[24:20]),
        .rd_addr  (instr[11:7]),
        .rd_data  (result),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    imm_gen u_imm_gen (
        .instr   (instr),
        .imm_out (imm_out)
    );

    // =========================================================================
    // Execution Stage (ALU Input Mux & ALU)
    // =========================================================================
    // ALU operand B mux: selects rs2_data for R-Type/Branch, otherwise imm_out
    assign alu_b = alu_src_b ? imm_out : rs2_data;

    alu u_alu (
        .a      (rs1_data),
        .b      (alu_b),
        .alu_op (alu_op),
        .result (alu_result),
        .zero   (alu_zero)
    );

    // =========================================================================
    // Data Memory & Write-Back Mux
    // =========================================================================
    dmem u_dmem (
        .clk  (clk),
        .we   (mem_write),
        .addr (alu_result),
        // For SW, the effective memory address is computed by the ALU (rs1 + imm),
        // while the store data always comes from the second read port (rs2_data).
        .wd   (rs2_data),
        .rd   (dmem_rd)
    );

    always_comb begin
        unique case (result_src)
            RESULT_ALU: result = alu_result;
            RESULT_MEM: result = dmem_rd;
            RESULT_PC4: result = pc_plus4;
            RESULT_IMM: result = imm_out;
            default:    result = alu_result;
        endcase
    end

endmodule