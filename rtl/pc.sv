import riscv_pkg::*;
// the stall operation in hazard unit requre the pc to hold the current value, so we need a enable signal to control the update of pc

module pc (
    input  logic            clk,
    input  logic            rst_n,
    input  logic            en,
    input  logic [XLEN-1:0] pc_next,
    output logic [XLEN-1:0] pc
);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pc <= '0;
        end else if (en) begin
            pc <= pc_next;
        end
    end

endmodule