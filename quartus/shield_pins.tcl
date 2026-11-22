# shield_pins.tcl : Arduino header pins for the shield bring-up project.
# Run AFTER the DE10-Lite lab pin script (gives max10_clk1_50, sw, key, ledr, hex0-hex5):
#   Tools > Tcl Scripts > de10_lite_pins.tcl > Run, then the same for this file.
# Pin numbers are from the DE10-Lite golden top (ARDUINO_IO).

set ard_pins {PIN_AB5 PIN_AB6 PIN_AB7 PIN_AB8 PIN_AB9 PIN_Y10 PIN_AA11 PIN_AA12 \
              PIN_AB17 PIN_AA17 PIN_AB19 PIN_AA19 PIN_Y19 PIN_AB20 PIN_AB21 PIN_AA20}

for {set i 0} {$i < 16} {incr i} {
    set_location_assignment [lindex $ard_pins $i] -to "arduino_io\[$i\]"
    set_instance_assignment -name IO_STANDARD "3.3-V LVTTL" -to "arduino_io\[$i\]"
}

# pins this design doesn't drive stay inputs (never fight the shield)
set_global_assignment -name RESERVE_ALL_UNUSED_PINS_WEAK_PULLUP "AS INPUT TRI-STATED"
