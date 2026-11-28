// b4_mosfet.sv
// Block 4: MOSFET low-side switch.
// SW8 down: SW9 turns the load fully on or off.
// SW8 up: 1 kHz PWM with duty = SW[7:0]/256 (dim an LED, slow a fan).
import shield_cfg_pkg::*;

module b4_mosfet (
    input  logic        max10_clk1_50,
    input  logic [9:0]  sw,
    input  logic [1:0]  key,
    output logic [9:0]  ledr,
    inout  wire  [15:0] arduino_io
);

    logic clk;
    logic rst_n;

    assign clk = max10_clk1_50;
    assign rst_n = key[0];

    logic [9:0] sw_meta;
    logic [9:0] sw_s;

    always_ff @(posedge clk) begin
        sw_meta <= sw;
        sw_s <= sw_meta;
    end

    // 1 kHz = 50,000 clocks per period, 256 duty steps
    localparam int PERIOD = 50_000;

    logic [15:0] cnt;
    logic pwm;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt <= '0;
            pwm <= 1'b0;
        end else begin
            if (cnt == PERIOD-1) begin
                cnt <= '0;
            end else begin
                cnt <= cnt + 1'b1;
            end

            // high while cnt < duty * 50,000/256, about 195 clocks per step
            pwm <= (cnt < ({8'd0, sw_s[7:0]} * 16'd195));
        end
    end

    logic gate;
    assign gate = sw_s[8] ? pwm : sw_s[9];

    genvar i;
    generate
        for (i = 0; i < 16; i++) begin : g_io
            if (i == MOSFET_IO) begin
                assign arduino_io[i] = gate;
            end else begin
                assign arduino_io[i] = 1'bz;
            end
        end
    endgenerate

    assign ledr[7:0] = sw_s[7:0];
    assign ledr[8] = sw_s[8];
    assign ledr[9] = gate;

endmodule
