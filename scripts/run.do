# ניקוי ויצירת ספריית עבודה מחדש
if {[file exists work]} {
    vdel -lib work -all
}
vlib work
vmap work work

# קומפילציה של כל קבצי ה-SystemVerilog
vlog -sv +incdir+../rtl ../rtl/riscv_pkg.sv ../rtl/cpu_top.sv ../tb/tb_top.sv

# טעינת הסימולציה (+acc שומר גישה לכל האותות הפנימיים לצפייה בגלים)
vsim -voptargs="+acc" work.tb_top

# הוספת אותות לחלון הגלים והרצה
add wave -position insertpoint sim:/tb_top/dut/*
run -all
wave zoom full