# Clean up any active simulation and previous compiled library
# Run Python ISA Golden Model to generate sim/golden_trace.txt from sw/program.hex
if {[catch {exec python ../scripts/golden_model.py} py_msg]} {
    if {[catch {exec py ../scripts/golden_model.py} py_msg]} {
        puts "ERROR: Python Golden Model failed: $py_msg"
        return
    }
}
puts $py_msg

if {[batch_mode] == 0} {
    catch {quit -sim}
    catch {delete wave *}
}
if {[file exists work]} {
    vdel -lib work -all
}
vlib work

# Compile package first, followed by RTL modules and top-level testbench
vlog -sv ../rtl/riscv_pkg.sv
vlog -sv ../rtl/pc.sv
vlog -sv ../rtl/imem.sv
vlog -sv ../rtl/control_unit.sv
vlog -sv ../rtl/reg_file.sv
vlog -sv ../rtl/imm_gen.sv
vlog -sv ../rtl/alu.sv
vlog -sv ../rtl/dmem.sv
vlog -sv ../rtl/cpu_top.sv
vlog -sv ../tb/tb_top.sv

# Launch simulation with full signal visibility (+acc) for waveform inspection
vsim -voptargs="+acc" work.tb_top

# Configure waveform groups (GUI mode only)
if {[batch_mode] == 0} {
    add wave -divider "1. Clock, Reset & Fetch"
    add wave /tb_top/clk /tb_top/rst_n
    add wave -radix hex /tb_top/debug_pc /tb_top/dut/instr

    add wave -divider "2. Control Unit"
    add wave -radix symbolic /tb_top/dut/u_control_unit/opcode
    add wave -radix symbolic /tb_top/dut/u_control_unit/alu_op
    add wave -radix symbolic /tb_top/dut/u_control_unit/result_src
    add wave /tb_top/dut/pc_src /tb_top/dut/alu_src_b /tb_top/dut/mem_write /tb_top/dut/reg_write /tb_top/dut/alu_zero

    add wave -divider "3. Datapath & ALU"
    add wave -radix decimal /tb_top/dut/rs1_data /tb_top/dut/rs2_data /tb_top/dut/imm_out /tb_top/dut/alu_b /tb_top/dut/alu_result

    add wave -divider "4. Memory & Write-Back"
    add wave -radix decimal /tb_top/dut/dmem_rd /tb_top/dut/result
    add wave -radix decimal /tb_top/dut/u_dmem/mem[4]
    add wave -radix decimal /tb_top/dut/u_reg_file/rd_addr
    add wave -radix decimal /tb_top/dut/u_reg_file/regs
}

# Run until $stop and fit waveform window
run -all
if {[batch_mode] == 0} {
    wave zoom full
}