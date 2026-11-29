// tb_b3_b4.sv : measures servo and MOSFET pulse widths in clock cycles
`timescale 1ns/1ps
module tb_b3_b4;
    logic clk = 0; always #10 clk = ~clk;
    logic [9:0] sw = 0, ledr_s, ledr_m;
    logic [1:0] key = 2'b10;
    tri1 [15:0] aio_s, aio_m;

    b3_servo  u_s (.max10_clk1_50(clk), .sw(sw), .key(key), .ledr(ledr_s), .arduino_io(aio_s));
    b4_mosfet u_m (.max10_clk1_50(clk), .sw(sw), .key(key), .ledr(ledr_m), .arduino_io(aio_m));
    wire servo = aio_s[shield_cfg_pkg::SERVO1_IO];
    wire gate  = aio_m[shield_cfg_pkg::MOSFET_IO];

    task automatic measure(input logic sig_sel, output integer hi, output integer per);
        integer t_r1, t_f, t_r2;
        if (sig_sel == 0) begin
            @(posedge servo); t_r1 = $time; @(negedge servo); t_f = $time; @(posedge servo); t_r2 = $time;
        end else begin
            @(posedge gate);  t_r1 = $time; @(negedge gate);  t_f = $time; @(posedge gate);  t_r2 = $time;
        end
        hi = (t_f - t_r1) / 20; per = (t_r2 - t_r1) / 20;
    endtask

    integer hi, per;
    initial begin
        #100 key = 2'b11;
        sw = 10'd0;             repeat (5) @(posedge clk); measure(0, hi, per);
        $display("servo SW=0   : high=%0d cycles (%.4f ms) period=%0d (%.3f ms)", hi, hi/50000.0, per, per/50000.0);
        sw = 10'd255;           repeat (5) @(posedge clk); measure(0, hi, per); measure(0, hi, per);
        $display("servo SW=255 : high=%0d cycles (%.4f ms) period=%0d", hi, hi/50000.0, per);
        sw = 10'h100 | 10'd128; repeat (5) @(posedge clk); measure(1, hi, per); measure(1, hi, per);
        $display("mosfet PWM 128: high=%0d of %0d cycles (%.1f%%), %.1f Hz", hi, per, 100.0*hi/per, 50e6/per);
        $finish;
    end
endmodule
