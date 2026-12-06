// b2_tmp75.sv : Block 2 - read the TMP75 over I2C and show the temperature.
// SW0 down: "-23.2 C"-style decimal on HEX5..HEX0. SW0 up: raw MSB LSB in hex on HEX3..HEX0.
// LEDR0 = NACK error (address/wiring), LEDR1 = I2C busy, LEDR2 = valid reading. KEY0 = reset.
// HEX ports are 8 bits with bit 7 = decimal point (active low).
import shield_cfg_pkg::*;
module b2_tmp75 #(
    parameter int QTR         = 125,
    parameter int INIT_WAIT   = 50_000,
    parameter int WAIT_CYCLES = 12_500_000
) (
    input  logic        max10_clk1_50,
    input  logic [9:0]  sw,
    input  logic [1:0]  key,
    output logic [9:0]  ledr,
    output logic [7:0]  hex0, hex1, hex2, hex3, hex4, hex5,
    inout  wire  [15:0] arduino_io
);
    logic clk, rst_n;
    assign clk   = max10_clk1_50;
    assign rst_n = key[0];

    logic        sda_low, scl_low, valid, nack_err, busy;
    logic [11:0] temp_raw;
    logic [7:0]  msb, lsb;

    tmp75_ctrl #(.QTR(QTR), .INIT_WAIT(INIT_WAIT), .WAIT_CYCLES(WAIT_CYCLES), .ADDR(TMP75_ADDR)) u_ctrl (
        .clk(clk), .rst_n(rst_n),
        .temp_raw(temp_raw), .msb(msb), .lsb(lsb),
        .valid(valid), .nack_err(nack_err), .busy(busy),
        .sda_low(sda_low), .scl_low(scl_low), .sda_in(arduino_io[SDA_IO])
    );

    // open-drain: only ever drive 0, otherwise high-Z (the shield's pull-ups make it 1)
    genvar i;
    generate
        for (i = 0; i < 16; i++) begin : g_io
            if      (i == SDA_IO) assign arduino_io[i] = sda_low ? 1'b0 : 1'bz;
            else if (i == SCL_IO) assign arduino_io[i] = scl_low ? 1'b0 : 1'bz;
            else                  assign arduino_io[i] = 1'bz;
        end
    endgenerate

    // ---- tenths of a degree: raw * 10 / 16 (signed) ----
    logic signed [15:0] raw_s, t10;
    logic        [15:0] mag;
    logic               neg;
    assign raw_s = {{4{temp_raw[11]}}, temp_raw};
    assign t10   = (raw_s * 16'sd10) >>> 4;
    assign neg   = t10[15];
    assign mag   = neg ? -t10 : t10;

    logic [3:0] d_hund, d_tens, d_ones, d_tenth;
    assign d_tenth = 4'(mag % 10);
    assign d_ones  = 4'((mag / 10) % 10);
    assign d_tens  = 4'((mag / 100) % 10);
    assign d_hund  = 4'((mag / 1000) % 10);

    // ---- displays ----
    logic raw_mode;
    assign raw_mode = sw[0];

    logic [6:0] s0, s1, s2, s3, s4;
    logic [3:0] v0, v1, v2, v3, v4;
    logic       b2, b3, b4;

    always_comb begin
        if (raw_mode) begin
            {v3, v2, v1, v0} = {msb, lsb};
            v4 = 4'h0; b4 = 1'b1; b3 = 1'b0; b2 = 1'b0;
        end else begin
            v0 = 4'hC;          // "C"
            v1 = d_tenth;
            v2 = d_ones;
            v3 = d_tens;
            v4 = d_hund;
            b2 = 1'b0;
            b3 = (mag < 100);   // hide leading zeros
            b4 = (mag < 1000);
        end
    end

    hex7seg u_h0 (.val(v0), .blank(1'b0), .seg(s0));
    hex7seg u_h1 (.val(v1), .blank(1'b0), .seg(s1));
    hex7seg u_h2 (.val(v2), .blank(b2),   .seg(s2));
    hex7seg u_h3 (.val(v3), .blank(b3),   .seg(s3));
    hex7seg u_h4 (.val(v4), .blank(b4),   .seg(s4));

    localparam logic [7:0] DASH = 8'b1011_1111;   // segment g only, DP off
    localparam logic [7:0] OFF  = 8'b1111_1111;

    always_comb begin
        if (!valid) begin
            {hex5, hex4, hex3, hex2, hex1, hex0} = {6{DASH}};  // "------" until first read
        end else if (raw_mode) begin
            hex0 = {1'b1, s0}; hex1 = {1'b1, s1}; hex2 = {1'b1, s2}; hex3 = {1'b1, s3};
            hex4 = OFF; hex5 = OFF;
        end else begin
            hex0 = {1'b1, s0};
            hex1 = {1'b1, s1};
            hex2 = {1'b0, s2};             // decimal point after the ones digit
            hex3 = {1'b1, s3};
            hex4 = {1'b1, s4};
            hex5 = neg ? DASH : OFF;       // minus sign
        end
    end

    assign ledr = {7'd0, valid, busy, nack_err};
endmodule
