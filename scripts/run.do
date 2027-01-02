# Run from sim/ directory: do ../scripts/run.do

# 1. Generate fresh golden trace from sw/program.hex
exec python ../scripts/golden_model.py

# 2. Clean and recreate work library
if {[file exists work]} {
    vdel -lib work -all
}
vlib work

# 3. Compile RTL and Testbench in dependency order
vlog -sv ../rtl/riscv_pkg.sv
vlog -sv ../rtl/pc.sv
vlog -sv ../rtl/imem.sv
vlog -sv ../rtl/control_unit.sv
vlog -sv ../rtl/reg_file.sv
vlog -sv ../rtl/imm_gen.sv
vlog -sv ../rtl/alu.sv
vlog -sv ../rtl/dmem.sv
vlog -sv ../rtl/hazard_unit.sv
vlog -sv ../rtl/cpu_top.sv
vlog -sv ../tb/tb_top.sv

# 4. Launch simulation
vsim -voptargs=+acc work.tb_top

# 5. Configure Waveform Window
delete wave *

add wave -divider "Clock & Reset"
add wave -radix hexadecimal /tb_top/clk
add wave -radix hexadecimal /tb_top/rst_n

add wave -divider "5-Stage Pipeline Registers"
add wave -radix hexadecimal /tb_top/dut/if_id
add wave -radix hexadecimal /tb_top/dut/id_ex
add wave -radix hexadecimal /tb_top/dut/ex_mem
add wave -radix hexadecimal /tb_top/dut/mem_wb
add wave -radix hexadecimal /tb_top/dut/result_wb

add wave -divider "Day 6: Hazard & Forwarding Control"
add wave -radix unsigned    /tb_top/dut/u_hazard_unit/forward_a_ex
add wave -radix unsigned    /tb_top/dut/u_hazard_unit/forward_b_ex
add wave -radix binary      /tb_top/dut/u_hazard_unit/stall_if
add wave -radix binary      /tb_top/dut/u_hazard_unit/stall_id
add wave -radix binary      /tb_top/dut/u_hazard_unit/flush_id
add wave -radix binary      /tb_top/dut/u_hazard_unit/flush_ex
add wave -radix binary      /tb_top/dut/pc_src_ex

add wave -divider "Data Memory & Registers"
add wave -radix signed      /tb_top/dut/u_dmem/mem[0]
add wave -radix signed      /tb_top/dut/u_dmem/mem[1]
add wave -radix signed      /tb_top/dut/u_reg_file/regs

# 6. Run until Scoreboard completes
run -all
wave zoom full