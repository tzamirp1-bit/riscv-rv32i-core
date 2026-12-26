import riscv_pkg::*;

module reg_file (
    input  logic            clk,
    input  logic            rst_n,
    input  logic            we,
    input  logic [4:0]      rs1_addr, // from opcode [19:15]
    input  logic [4:0]      rs2_addr, // from opcode [24:20]
    input  logic [4:0]      rd_addr,  // from opcode [11:7]
    input  logic [XLEN-1:0] rd_data,
    output logic [XLEN-1:0] rs1_data,
    output logic [XLEN-1:0] rs2_data
);

    // 32 general-purpose registers, 32 bits wide
    logic [XLEN-1:0] regs [0:31];

    // Synchronous write with asynchronous active-low reset
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int i = 0; i < 32; i++) begin
                regs[i] <= '0;
            end
        end else if (we && (rd_addr != 5'd0)) begin
            // x0 is read-only zero; ignore writes to address 0
            regs[rd_addr] <= rd_data;
        end
    end

    // Asynchronous (combinational) dual-port reads
    assign rs1_data = (rs1_addr == 5'd0) ? '0 : regs[rs1_addr];
    assign rs2_data = (rs2_addr == 5'd0) ? '0 : regs[rs2_addr];

endmodule