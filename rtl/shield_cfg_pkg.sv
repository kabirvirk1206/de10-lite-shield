// shield_cfg_pkg.sv
// Arduino pin used by each block on the shield (from the schematic).
// All the bring-up tops import this.
//
// On the DE10-Lite ARDUINO_IO[0..13] = D0..D13, [14] = SDA, [15] = SCL.
// SDA/SCL are the top-row pins next to AREF. A4/A5 go to the ADC, not the FPGA.
package shield_cfg_pkg;

    // D8, user LED (LED2 + R5 from 3.3V)
    localparam int LED_IO = 8;

    // D4 and D7, servo headers J6 and J7
    localparam int SERVO1_IO = 4;
    localparam int SERVO2_IO = 7;

    // D6, Q1 gate through R6
    localparam int MOSFET_IO = 6;

    // fixed by the DE10-Lite
    localparam int SDA_IO = 14;
    localparam int SCL_IO = 15;

    // LED anode is on 3.3V so the pin sinks it, 0 = on
    localparam bit LED_ACTIVE_HIGH = 1'b0;

    // A2/A1/A0 all tied to GND
    localparam logic [6:0] TMP75_ADDR = 7'h48;

endpackage
