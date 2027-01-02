import riscv_pkg::*;

module hazard_unit (
    // ID stage source register addresses
    input  logic [4:0]  rs1_id,
    input  logic [4:0]  rs2_id,

    // EX stage register addresses and control signals
    input  logic [4:0]  rs1_ex,
    input  logic [4:0]  rs2_ex,
    input  logic [4:0]  rd_ex,
    input  result_src_e result_src_ex,
    input  logic        pc_src_ex,

    // MEM stage destination register and write-enable
    input  logic [4:0]  rd_mem,
    input  logic        reg_write_mem,

    // WB stage destination register and write-enable
    input  logic [4:0]  rd_wb,
    input  logic        reg_write_wb,

    // Forwarding mux selectors (00: ID/EX, 01: MEM/WB, 10: EX/MEM)
    output logic [1:0]  forward_a_ex,
    output logic [1:0]  forward_b_ex,

    // Pipeline stall and flush control outputs
    output logic        stall_if,
    output logic        stall_id,
    output logic        flush_id,
    output logic        flush_ex
);

    logic lw_stall;

    // =========================================================================
    // 1. Data Hazard Forwarding (EX/MEM stage has priority over MEM/WB stage)
    // =========================================================================
    always_comb begin
        // Forwarding selector for ALU operand A
        if (reg_write_mem && (rd_mem != 5'd0) && (rd_mem == rs1_ex)) begin
            forward_a_ex = 2'b10;
        end else if (reg_write_wb && (rd_wb != 5'd0) && (rd_wb == rs1_ex)) begin
            forward_a_ex = 2'b01;
        end else begin
            forward_a_ex = 2'b00;
        end

        // Forwarding selector for source B (ALU operand B and SW store data)
        if (reg_write_mem && (rd_mem != 5'd0) && (rd_mem == rs2_ex)) begin
            forward_b_ex = 2'b10;
        end else if (reg_write_wb && (rd_wb != 5'd0) && (rd_wb == rs2_ex)) begin
            forward_b_ex = 2'b01;
        end else begin
            forward_b_ex = 2'b00;
        end
    end

    // =========================================================================
    // 2. Load-Use Hazard Detection (1-cycle stall + NOP bubble in EX)
    // =========================================================================
    assign lw_stall = (result_src_ex == RESULT_MEM) &&
                      (rd_ex != 5'd0) &&
                      ((rd_ex == rs1_id) || (rd_ex == rs2_id));

    // =========================================================================
    // 3. Combined Stall and Control Hazard Flush Signals
    // =========================================================================
    assign stall_if = lw_stall;
    assign stall_id = lw_stall;
    assign flush_id = pc_src_ex;
    assign flush_ex = lw_stall || pc_src_ex;

endmodule