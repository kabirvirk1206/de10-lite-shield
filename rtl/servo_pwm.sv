// servo_pwm.sv
// 50 Hz servo pulse from the 50 MHz clock.
// pulse_ticks is the high time in clocks: 50,000 = 1.0 ms, 100,000 = 2.0 ms
module servo_pwm #(
    parameter int PERIOD = 1_000_000    // 20 ms at 50 MHz
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [16:0] pulse_ticks,
    output logic        servo_out,
    output logic        frame_tick      // one clock pulse every period
);

    // 20 bits since 2^20 > 1,000,000
    logic [19:0] cnt;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt <= '0;
        end else if (cnt == PERIOD-1) begin
            cnt <= '0;
        end else begin
            cnt <= cnt + 1'b1;
        end
    end

    assign frame_tick = (cnt == PERIOD-1);

    // register the compare so the output can't glitch
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            servo_out <= 1'b0;
        end else begin
            servo_out <= ({3'd0, pulse_ticks} > cnt);
        end
    end

endmodule
