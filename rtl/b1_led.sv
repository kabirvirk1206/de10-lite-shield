// b1_led.sv
// Block 1: SW0 turns on the user LED on the shield (and LEDR0).
import shield_cfg_pkg::*;

module b1_led (
    input  logic [9:0]  sw,
    output logic [9:0]  ledr,
    inout  wire  [15:0] arduino_io
);

    logic led_on;
    assign led_on = sw[0];

    // only drive the LED pin, leave the rest high-Z
    genvar i;
    generate
        for (i = 0; i < 16; i++) begin : g_io
            if (i == LED_IO) begin
                assign arduino_io[i] = LED_ACTIVE_HIGH ? led_on : ~led_on;
            end else begin
                assign arduino_io[i] = 1'bz;
            end
        end
    endgenerate

    assign ledr = {9'd0, led_on};

endmodule
