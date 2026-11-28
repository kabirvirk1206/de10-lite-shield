// servo_pwm.sv : 50 Hz servo pulse generator for a 50 MHz clock
// pulse_ticks = high time in clocks (50,000 = 1.0 ms, 100,000 = 2.0 ms)
module servo_pwm #(
    parameter int PERIOD = 1_000_000          // 20 ms at 50 MHz
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [16:0] pulse_ticks,
    output logic        servo_out,
    output logic        frame_tick            // 1-cycle pulse once per period
);
    logic [19:0] cnt;                         // 2^20 > 1,000,000

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)               cnt <= '0;
        else if (cnt == PERIOD-1) cnt <= '0;
        else                      cnt <= cnt + 1'b1;
    end

    assign frame_tick = (cnt == PERIOD-1);

    // registered compare so the output never glitches
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) servo_out <= 1'b0;
        else        servo_out <= ({3'd0, pulse_ticks} > cnt);
    end
endmodule
