// shield_cfg_pkg.sv
// Which Arduino pin each shield block uses (from hardware/de10-lite-shield.sch.json).
// Every bring-up top uses this one file.
//
// DE10-Lite naming: ARDUINO_IO[0..13] = D0..D13, ARDUINO_IO[14] = SDA, ARDUINO_IO[15] = SCL
// (the top-row SDA/SCL pins next to AREF; A4/A5 go to the ADC, not to FPGA pins).
package shield_cfg_pkg;
    localparam int LED_IO          = 8;    // USER LED (LED2 + R5 from +3V3) -> D8
    localparam int SERVO1_IO       = 4;    // SERVO 1 IN (J6) -> D4
    localparam int SERVO2_IO       = 7;    // SERVO 2 IN (J7) -> D7
    localparam int MOSFET_IO       = 6;    // Q1 gate (via R6) -> D6
    localparam int SDA_IO          = 14;   // top-row SDA (fixed by the DE10-Lite)
    localparam int SCL_IO          = 15;   // top-row SCL (fixed by the DE10-Lite)
    localparam bit LED_ACTIVE_HIGH = 1'b0; // LED anode on +3V3, so the pin sinks: 0 = on
    localparam logic [6:0] TMP75_ADDR = 7'h48; // A2/A1/A0 tied to GND
endpackage
