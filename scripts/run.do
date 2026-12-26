# Clean and recreate work library
if {[file exists work]} {
    vdel -lib work -all
}
vlib work
vmap work work

# 1. Compile Package FIRST
vlog -sv +incdir+../rtl ../rtl/riscv_pkg.sv

# 2. Compile RTL Modules
vlog -sv +incdir+../rtl \
    ../rtl/pc.sv \
    ../rtl/imem.sv \
    ../rtl/reg_file.sv \
    ../rtl/imm_gen.sv \
    ../rtl/alu.sv \
    ../rtl/dmem.sv \
    ../rtl/cpu_top.sv

# 3. Compile Testbenches separately (avoids timescale warning vlog-13543)
vlog -sv +incdir+../rtl ../tb/tb_top.sv
vlog -sv +incdir+../rtl ../tb/tb_datapath.sv

# 4. Load Day 2 Datapath Testbench with full visibility (+acc)
vsim -voptargs="+acc" work.tb_datapath

# Add waves grouped by module
add wave -divider "Test Progress & Clock"
add wave -radix unsigned /tb_datapath/test_id
add wave -radix binary   /tb_datapath/clk
add wave -radix binary   /tb_datapath/rst_n

add wave -divider "1. PC & Instruction Memory"
add wave -radix unsigned /tb_datapath/pc_curr
add wave -radix hex      /tb_datapath/imem_instr

add wave -divider "2. Register File"
add wave -radix binary   /tb_datapath/rf_we
add wave -radix unsigned /tb_datapath/rs1_addr
add wave -radix unsigned /tb_datapath/rs2_addr
add wave -radix unsigned /tb_datapath/rd_addr
add wave -radix hex      /tb_datapath/rd_data
add wave -radix hex      /tb_datapath/rs1_data
add wave -radix hex      /tb_datapath/rs2_data

add wave -divider "3. ALU"
add wave -radix symbolic /tb_datapath/alu_op
add wave -radix decimal  /tb_datapath/alu_a
add wave -radix decimal  /tb_datapath/alu_b
add wave -radix decimal  /tb_datapath/alu_result
add wave -radix binary   /tb_datapath/alu_zero

add wave -divider "4. Immediate Generator"
add wave -radix hex      /tb_datapath/imm_instr
add wave -radix decimal  /tb_datapath/imm_out

add wave -divider "5. Data Memory"
add wave -radix binary   /tb_datapath/dmem_we
add wave -radix unsigned /tb_datapath/dmem_addr
add wave -radix hex      /tb_datapath/dmem_wd
add wave -radix hex      /tb_datapath/dmem_rd

run -all
wave zoom full