// b2_tmp75.sv
// Block 2: read the TMP75 over I2C and show the temperature.
// SW0 down: decimal like "-23.2 C" on HEX5..HEX0. SW0 up: raw MSB and LSB in hex on HEX3..HEX0.
// LEDR0 = NACK error (address or wiring), LEDR1 = I2C busy, LEDR2 = valid reading. KEY0 is reset.
// The HEX ports are 8 bits, bit 7 is the decimal point (active low).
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
    output logic [7:0]  hex0,
    output logic [7:0]  hex1,
    output logic [7:0]  hex2,
    output logic [7:0]  hex3,
    output logic [7:0]  hex4,
    output logic [7:0]  hex5,
    inout  wire  [15:0] arduino_io
);

    logic clk;
    logic rst_n;

    assign clk = max10_clk1_50;
    assign rst_n = key[0];

    logic        sda_low;
    logic        scl_low;
    logic        valid;
    logic        nack_err;
    logic        busy;
    logic [11:0] temp_raw;
    logic [7:0]  msb;
    logic [7:0]  lsb;

    tmp75_ctrl #(
        .QTR         (QTR),
        .INIT_WAIT   (INIT_WAIT),
        .WAIT_CYCLES (WAIT_CYCLES),
        .ADDR        (TMP75_ADDR)
    ) u_ctrl (
        .clk      (clk),
        .rst_n    (rst_n),
        .temp_raw (temp_raw),
        .msb      (msb),
        .lsb      (lsb),
        .valid    (valid),
        .nack_err (nack_err),
        .busy     (busy),
        .sda_low  (sda_low),
        .scl_low  (scl_low),
        .sda_in   (arduino_io[SDA_IO])
    );

    // open drain: only ever drive 0, otherwise high-Z and the pull-ups make it 1
    genvar i;
    generate
        for (i = 0; i < 16; i++) begin : g_io
            if (i == SDA_IO) begin
                assign arduino_io[i] = sda_low ? 1'b0 : 1'bz;
            end else if (i == SCL_IO) begin
                assign arduino_io[i] = scl_low ? 1'b0 : 1'bz;
            end else begin
                assign arduino_io[i] = 1'bz;
            end
        end
    endgenerate

    // tenths of a degree: raw * 10 / 16, signed
    logic signed [15:0] raw_s;
    logic signed [15:0] t10;
    logic        [15:0] mag;
    logic               neg;

    assign raw_s = {{4{temp_raw[11]}}, temp_raw};
    assign t10 = (raw_s * 16'sd10) >>> 4;
    assign neg = t10[15];
    assign mag = neg ? -t10 : t10;

    // split into digits
    logic [3:0] d_hund;
    logic [3:0] d_tens;
    logic [3:0] d_ones;
    logic [3:0] d_tenth;

    assign d_tenth = 4'(mag % 10);
    assign d_ones = 4'((mag / 10) % 10);
    assign d_tens = 4'((mag / 100) % 10);
    assign d_hund = 4'((mag / 1000) % 10);

    logic raw_mode;
    assign raw_mode = sw[0];

    // segment patterns
    logic [6:0] s0;
    logic [6:0] s1;
    logic [6:0] s2;
    logic [6:0] s3;
    logic [6:0] s4;

    // digit values
    logic [3:0] v0;
    logic [3:0] v1;
    logic [3:0] v2;
    logic [3:0] v3;
    logic [3:0] v4;

    // blank flags
    logic b2;
    logic b3;
    logic b4;

    // what each digit shows
    always_comb begin
        if (raw_mode) begin
            {v3, v2, v1, v0} = {msb, lsb};
            v4 = 4'h0;
            b4 = 1'b1;
            b3 = 1'b0;
            b2 = 1'b0;
        end else begin
            v0 = 4'hC;      // "C"
            v1 = d_tenth;
            v2 = d_ones;
            v3 = d_tens;
            v4 = d_hund;
            b2 = 1'b0;
            // hide leading zeros
            b3 = (mag < 100);
            b4 = (mag < 1000);
        end
    end

    hex7seg u_h0 (
        .val   (v0),
        .blank (1'b0),
        .seg   (s0)
    );

    hex7seg u_h1 (
        .val   (v1),
        .blank (1'b0),
        .seg   (s1)
    );

    hex7seg u_h2 (
        .val   (v2),
        .blank (b2),
        .seg   (s2)
    );

    hex7seg u_h3 (
        .val   (v3),
        .blank (b3),
        .seg   (s3)
    );

    hex7seg u_h4 (
        .val   (v4),
        .blank (b4),
        .seg   (s4)
    );

    localparam logic [7:0] DASH = 8'b1011_1111;   // just segment g, DP off
    localparam logic [7:0] OFF  = 8'b1111_1111;

    always_comb begin
        if (!valid) begin
            // dashes until the first reading comes in
            hex0 = DASH;
            hex1 = DASH;
            hex2 = DASH;
            hex3 = DASH;
            hex4 = DASH;
            hex5 = DASH;
        end else if (raw_mode) begin
            hex0 = {1'b1, s0};
            hex1 = {1'b1, s1};
            hex2 = {1'b1, s2};
            hex3 = {1'b1, s3};
            hex4 = OFF;
            hex5 = OFF;
        end else begin
            hex0 = {1'b1, s0};
            hex1 = {1'b1, s1};
            hex2 = {1'b0, s2};      // decimal point after the ones digit
            hex3 = {1'b1, s3};
            hex4 = {1'b1, s4};
            hex5 = neg ? DASH : OFF;    // minus sign
        end
    end

    assign ledr = {7'd0, valid, busy, nack_err};

endmodule
