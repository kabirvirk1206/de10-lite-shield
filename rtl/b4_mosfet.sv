// b4_mosfet.sv : Block 4 - MOSFET low-side switch.
// SW8 down: SW9 switches the load fully on/off.
// SW8 up:   1 kHz PWM, duty = SW[7:0]/256 (dims an LED / slows a fan).
import shield_cfg_pkg::*;
module b4_mosfet (
    input  logic        max10_clk1_50,
    input  logic [9:0]  sw,
    input  logic [1:0]  key,
    output logic [9:0]  ledr,
    inout  wire  [15:0] arduino_io
);
    logic clk, rst_n;
    assign clk   = max10_clk1_50;
    assign rst_n = key[0];

    logic [9:0] sw_meta, sw_s;
    always_ff @(posedge clk) begin
        sw_meta <= sw;
        sw_s    <= sw_meta;
    end

    // 1 kHz PWM: 50,000 clocks per period, split into 256 duty steps
    localparam int PERIOD = 50_000;
    logic [15:0] cnt;
    logic        pwm;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt <= '0;
            pwm <= 1'b0;
        end else begin
            cnt <= (cnt == PERIOD-1) ? '0 : cnt + 1'b1;
            // high while cnt < duty * 50,000/256 (~195 clocks per step)
            pwm <= (cnt < ({8'd0, sw_s[7:0]} * 16'd195));
        end
    end

    logic gate;
    assign gate = sw_s[8] ? pwm : sw_s[9];

    genvar i;
    generate
        for (i = 0; i < 16; i++) begin : g_io
            if (i == MOSFET_IO) assign arduino_io[i] = gate;
            else                assign arduino_io[i] = 1'bz;
        end
    endgenerate

    assign ledr[7:0] = sw_s[7:0];
    assign ledr[8]   = sw_s[8];
    assign ledr[9]   = gate;
endmodule
