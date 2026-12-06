#!/usr/bin/env bash
# run_sims.sh : runs every testbench with Icarus Verilog. Run from the repo root.
set -e
B=rtl/shield_cfg_pkg.sv
echo "== tb_b2_tmp75 (TMP75 at 0x48) =="
iverilog -g2012 -o tb.vvp  $B rtl/hex7seg.sv rtl/i2c_master.sv rtl/tmp75_ctrl.sv rtl/b2_tmp75.sv sim/tb_b2_tmp75.sv && vvp -n tb.vvp
echo "== tb_b2_tmp75 (wrong address, expect NACK) =="
iverilog -g2012 -Ptb_b2_tmp75.SLAVE_ADDR=73 -o tbn.vvp $B rtl/hex7seg.sv rtl/i2c_master.sv rtl/tmp75_ctrl.sv rtl/b2_tmp75.sv sim/tb_b2_tmp75.sv && vvp -n tbn.vvp
echo "== tb_b3_b4 (servo + MOSFET timing) =="
iverilog -g2012 -o tb2.vvp $B rtl/servo_pwm.sv rtl/b3_servo.sv rtl/b4_mosfet.sv sim/tb_b3_b4.sv && vvp -n tb2.vvp
rm -f tb.vvp tbn.vvp tb2.vvp
