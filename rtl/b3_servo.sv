// b3_servo.sv
// Block 3: SW7..0 set the servo angle, SW9 up = auto sweep. KEY0 is reset.
// SERVO 1 and SERVO 2 both get the same pulse.
import shield_cfg_pkg::*;

module b3_servo (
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

    // switches aren't synced to clk, so 2 flops first
    logic [9:0] sw_meta;
    logic [9:0] sw_s;

    always_ff @(posedge clk) begin
        sw_meta <= sw;
        sw_s <= sw_meta;
    end

    // manual mode: 50,000 + SW[7:0]*196 gives 1.000 ms to 1.9996 ms
    logic [16:0] manual_ticks;
    assign manual_ticks = 17'd50_000 + ({9'd0, sw_s[7:0]} * 17'd196);

    // sweep mode: move 500 ticks (10 us) every 20 ms frame, 2 s each way
    logic [16:0] sweep_ticks;
    logic up;
    logic frame_tick;
    logic servo_out;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sweep_ticks <= 17'd50_000;
            up <= 1'b1;
        end else if (frame_tick) begin
            if (up) begin
                if (sweep_ticks >= 17'd99_500) begin
                    up <= 1'b0;
                end else begin
                    sweep_ticks <= sweep_ticks + 17'd500;
                end
            end else begin
                if (sweep_ticks <= 17'd50_500) begin
                    up <= 1'b1;
                end else begin
                    sweep_ticks <= sweep_ticks - 17'd500;
                end
            end
        end
    end

    servo_pwm u_pwm (
        .clk         (clk),
        .rst_n       (rst_n),
        .pulse_ticks (sw_s[9] ? sweep_ticks : manual_ticks),
        .servo_out   (servo_out),
        .frame_tick  (frame_tick)
    );

    genvar i;
    generate
        for (i = 0; i < 16; i++) begin : g_io
            if (i == SERVO1_IO || i == SERVO2_IO) begin
                assign arduino_io[i] = servo_out;
            end else begin
                assign arduino_io[i] = 1'bz;
            end
        end
    endgenerate

    assign ledr[7:0] = sw_s[7:0];
    assign ledr[8] = servo_out;     // flickers dim with the pulses
    assign ledr[9] = sw_s[9];       // on in sweep mode

endmodule
