module cpu_top
    import riscv_pkg::*;
(
    input  logic            clk,
    input  logic            rst_n,
    output logic [XLEN-1:0] debug_pc
);

    // =========================================================================
    // Pipeline Registers
    // =========================================================================
    if_id_reg_t  if_id;
    id_ex_reg_t  id_ex;
    ex_mem_reg_t ex_mem;
    mem_wb_reg_t mem_wb;

    // =========================================================================
    // Hazard Control Signals
    // =========================================================================
    logic [1:0] forward_a_ex;
    logic [1:0] forward_b_ex;
    logic       stall_if;
    logic       stall_id;
    logic       flush_id;
    logic       flush_ex;

    // =========================================================================
    // Stage 1: Instruction Fetch (IF)
    // =========================================================================
    logic [XLEN-1:0] pc_if;
    logic [XLEN-1:0] pc_plus4_if;
    logic [XLEN-1:0] pc_next_if;
    logic [XLEN-1:0] instr_if;

    // Branch / Jump target and decision come from EX stage
    logic [XLEN-1:0] pc_target_ex;
    logic            pc_src_ex;

    assign pc_plus4_if = pc_if + 32'd4;
    assign pc_next_if  = pc_src_ex ? pc_target_ex : pc_plus4_if;

    pc u_pc (
        .clk     (clk),
        .rst_n   (rst_n),
        .en      (~stall_if),
        .pc_next (pc_next_if),
        .pc      (pc_if)
    );

    imem u_imem (
        .addr  (pc_if),
        .instr (instr_if)
    );

    // IF/ID Pipeline Register (flush takes priority over stall)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n || flush_id) begin
            if_id.instr    <= 32'h0000_0013; // NOP: addi x0, x0, 0
            if_id.pc       <= '0;
            if_id.pc_plus4 <= '0;
            if_id.valid    <= 1'b0;
        end else if (!stall_id) begin
            if_id.instr    <= instr_if;
            if_id.pc       <= pc_if;
            if_id.pc_plus4 <= pc_plus4_if;
            if_id.valid    <= 1'b1;
        end
    end

    // =========================================================================
    // Stage 2: Instruction Decode (ID)
    // =========================================================================
    logic [4:0]      rs1_id, rs2_id, rd_id;
    logic            reg_write_id, mem_write_id, alu_src_b_id;
    logic            branch_id, jump_id;
    result_src_e     result_src_id;
    alu_op_e         alu_op_id;
    logic [XLEN-1:0] rf_rs1_data, rf_rs2_data;
    logic [XLEN-1:0] rs1_data_id, rs2_data_id;
    logic [XLEN-1:0] imm_id;
    logic [XLEN-1:0] result_wb;

    assign rs1_id = if_id.instr[19:15];
    assign rs2_id = if_id.instr[24:20];
    assign rd_id  = if_id.instr[11:7];

    // Compatible with the locked control_unit interface
    control_unit u_control_unit (
        .instr      (if_id.instr),
        .result_src (result_src_id),
        .mem_write  (mem_write_id),
        .alu_op     (alu_op_id),
        .alu_src_b  (alu_src_b_id),
        .reg_write  (reg_write_id),
        .branch     (branch_id),
        .jump       (jump_id)
    );

    reg_file u_reg_file (
        .clk      (clk),
        .rst_n    (rst_n),
        .we       (mem_wb.reg_write),
        .rs1_addr (rs1_id),
        .rs2_addr (rs2_id),
        .rd_addr  (mem_wb.rd),
        .rd_data  (result_wb),
        .rs1_data (rf_rs1_data),
        .rs2_data (rf_rs2_data)
    );

    // Same-cycle WB-to-ID register bypass
    assign rs1_data_id = (mem_wb.reg_write && (mem_wb.rd != 5'd0) && (mem_wb.rd == rs1_id))
                         ? result_wb : rf_rs1_data;
    assign rs2_data_id = (mem_wb.reg_write && (mem_wb.rd != 5'd0) && (mem_wb.rd == rs2_id))
                         ? result_wb : rf_rs2_data;

    imm_gen u_imm_gen (
        .instr   (if_id.instr),
        .imm_out (imm_id)
    );

    // ID/EX Pipeline Register (flush injects a NOP bubble on stall or branch/jump)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n || flush_ex) begin
            id_ex            <= '0;
            id_ex.result_src <= RESULT_ALU;
            id_ex.alu_op     <= ALU_ADD;
        end else begin
            id_ex.reg_write  <= reg_write_id;
            id_ex.result_src <= result_src_id;
            id_ex.mem_write  <= mem_write_id;
            id_ex.jump       <= jump_id;
            id_ex.branch     <= branch_id;
            id_ex.branch_ne  <= if_id.instr[12]; // funct3[0]: 0 for BEQ, 1 for BNE
            id_ex.alu_op     <= alu_op_id;
            id_ex.alu_src_b  <= alu_src_b_id;
            id_ex.rs1_data   <= rs1_data_id;
            id_ex.rs2_data   <= rs2_data_id;
            id_ex.imm        <= imm_id;
            id_ex.rs1        <= rs1_id;
            id_ex.rs2        <= rs2_id;
            id_ex.rd         <= rd_id;
            id_ex.pc         <= if_id.pc;
            id_ex.pc_plus4   <= if_id.pc_plus4;
            id_ex.valid      <= if_id.valid;
        end
    end

    // =========================================================================
    // Stage 3: Execute (EX)
    // =========================================================================
    logic [XLEN-1:0] forward_val_mem;
    logic [XLEN-1:0] alu_a_ex;
    logic [XLEN-1:0] rs2_fwd_ex;
    logic [XLEN-1:0] alu_b_ex;
    logic [XLEN-1:0] alu_result_ex;
    logic            alu_zero_ex;
    logic            branch_cond_ex;

    // Forwarding mux for ALU operand A
    always_comb begin
        unique case (forward_a_ex)
            2'b00:   alu_a_ex = id_ex.rs1_data;
            2'b01:   alu_a_ex = result_wb;
            2'b10:   alu_a_ex = forward_val_mem;
            default: alu_a_ex = id_ex.rs1_data;
        endcase
    end

    // Forwarding mux for source B (feeds both ALU operand B and SW store data)
    always_comb begin
        unique case (forward_b_ex)
            2'b00:   rs2_fwd_ex = id_ex.rs2_data;
            2'b01:   rs2_fwd_ex = result_wb;
            2'b10:   rs2_fwd_ex = forward_val_mem;
            default: rs2_fwd_ex = id_ex.rs2_data;
        endcase
    end

    assign alu_b_ex = id_ex.alu_src_b ? id_ex.imm : rs2_fwd_ex;

    alu u_alu (
        .a      (alu_a_ex),
        .b      (alu_b_ex),
        .alu_op (id_ex.alu_op),
        .result (alu_result_ex),
        .zero   (alu_zero_ex)
    );

    assign pc_target_ex   = id_ex.pc + id_ex.imm;
    assign branch_cond_ex = id_ex.branch_ne ? ~alu_zero_ex : alu_zero_ex;
    assign pc_src_ex      = (id_ex.branch && branch_cond_ex) || id_ex.jump;

    // EX/MEM Pipeline Register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ex_mem <= '0;
        end else begin
            ex_mem.reg_write  <= id_ex.reg_write;
            ex_mem.result_src <= id_ex.result_src;
            ex_mem.mem_write  <= id_ex.mem_write;
            ex_mem.alu_result <= alu_result_ex;
            ex_mem.write_data <= rs2_fwd_ex;
            ex_mem.imm        <= id_ex.imm;
            ex_mem.rd         <= id_ex.rd;
            ex_mem.pc         <= id_ex.pc;
            ex_mem.pc_plus4   <= id_ex.pc_plus4;
            ex_mem.valid      <= id_ex.valid;
        end
    end

    // =========================================================================
    // Stage 4: Memory Access (MEM)
    // =========================================================================
    logic [XLEN-1:0] read_data_mem;

    // Select valid EX/MEM forwarding value across ALU, JAL (PC+4), and LUI (imm)
    always_comb begin
        unique case (ex_mem.result_src)
            RESULT_ALU: forward_val_mem = ex_mem.alu_result;
            RESULT_PC4: forward_val_mem = ex_mem.pc_plus4;
            RESULT_IMM: forward_val_mem = ex_mem.imm;
            default:    forward_val_mem = ex_mem.alu_result;
        endcase
    end

    dmem u_dmem (
        .clk  (clk),
        .we   (ex_mem.mem_write),
        .addr (ex_mem.alu_result),
        .wd   (ex_mem.write_data),
        .rd   (read_data_mem)
    );

    // MEM/WB Pipeline Register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mem_wb <= '0;
        end else begin
            mem_wb.reg_write  <= ex_mem.reg_write;
            mem_wb.result_src <= ex_mem.result_src;
            mem_wb.alu_result <= ex_mem.alu_result;
            mem_wb.read_data  <= read_data_mem;
            mem_wb.imm        <= ex_mem.imm;
            mem_wb.rd         <= ex_mem.rd;
            mem_wb.pc         <= ex_mem.pc;
            mem_wb.pc_plus4   <= ex_mem.pc_plus4;
            mem_wb.valid      <= ex_mem.valid;
        end
    end

    // =========================================================================
    // Stage 5: Write-Back (WB)
    // =========================================================================
    always_comb begin
        case (mem_wb.result_src)
            RESULT_ALU: result_wb = mem_wb.alu_result;
            RESULT_MEM: result_wb = mem_wb.read_data;
            RESULT_PC4: result_wb = mem_wb.pc_plus4;
            RESULT_IMM: result_wb = mem_wb.imm;
            default:    result_wb = mem_wb.alu_result;
        endcase
    end

    // =========================================================================
    // Hazard Unit Instantiation
    // =========================================================================
    hazard_unit u_hazard_unit (
        .rs1_id        (rs1_id),
        .rs2_id        (rs2_id),
        .rs1_ex        (id_ex.rs1),
        .rs2_ex        (id_ex.rs2),
        .rd_ex         (id_ex.rd),
        .result_src_ex (id_ex.result_src),
        .pc_src_ex     (pc_src_ex),
        .rd_mem        (ex_mem.rd),
        .reg_write_mem (ex_mem.reg_write),
        .rd_wb         (mem_wb.rd),
        .reg_write_wb  (mem_wb.reg_write),
        .forward_a_ex  (forward_a_ex),
        .forward_b_ex  (forward_b_ex),
        .stall_if      (stall_if),
        .stall_id      (stall_id),
        .flush_id      (flush_id),
        .flush_ex      (flush_ex)
    );

    // Expose retiring instruction PC for Scoreboard verification
    assign debug_pc = mem_wb.pc;

endmodule