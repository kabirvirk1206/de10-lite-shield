// i2c_master.sv
// Byte level I2C master. Single master, no clock stretching.
//
// Pulse go with a cmd and wait for done:
//   CMD_START - start (or repeated start)
//   CMD_STOP  - stop
//   CMD_WRITE - send din MSB first, ack_got = 0 if the slave ACKed
//   CMD_READ  - read a byte into dout, then send ack_send (0 = ACK, 1 = NACK)
//
// One SCL period is 4 quarters of QTR clocks. QTR = 125 at 50 MHz gives 100 kHz.
// The lines are open drain: *_low = 1 pulls the line low, 0 lets the pull-up take it high.
module i2c_master #(
    parameter int QTR = 125
) (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       go,
    input  logic [1:0] cmd,
    input  logic [7:0] din,
    input  logic       ack_send,
    output logic [7:0] dout,
    output logic       ack_got,
    output logic       busy,
    output logic       done,
    output logic       sda_low,
    output logic       scl_low,
    input  logic       sda_in      // straight from the pin, synced below
);

    localparam logic [1:0] CMD_START = 2'd0;
    localparam logic [1:0] CMD_STOP  = 2'd1;
    localparam logic [1:0] CMD_WRITE = 2'd2;
    localparam logic [1:0] CMD_READ  = 2'd3;

    // SDA comes from outside, 2 flop synchronizer
    logic sda_meta;
    logic sda_s;

    always_ff @(posedge clk) begin
        sda_meta <= sda_in;
        sda_s <= sda_meta;
    end

    // tick every quarter of an SCL period
    logic [$clog2(QTR)-1:0] qcnt;
    logic qtick;

    assign qtick = busy && (qcnt == QTR-1);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            qcnt <= '0;
        end else if (!busy) begin
            qcnt <= '0;
        end else if (qtick) begin
            qcnt <= '0;
        end else begin
            qcnt <= qcnt + 1'b1;
        end
    end

    logic [1:0] cur_cmd;
    logic [1:0] phase;      // quarter 0-3 of the SCL period
    logic [3:0] bitn;       // 0-7 data bits, 8 is the ack bit
    logic [7:0] sh;
    logic       ack_tx;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            busy <= 1'b0;
            done <= 1'b0;
            sda_low <= 1'b0;
            scl_low <= 1'b0;
            phase <= '0;
            bitn <= '0;
            sh <= '0;
            dout <= '0;
            ack_got <= 1'b1;
            ack_tx <= 1'b1;
            cur_cmd <= CMD_START;
        end else begin
            done <= 1'b0;

            if (!busy) begin
                if (go) begin
                    busy <= 1'b1;
                    cur_cmd <= cmd;
                    sh <= din;
                    ack_tx <= ack_send;
                    phase <= '0;
                    bitn <= '0;
                end
            end else if (qtick) begin
                case (cur_cmd)
                    // start: SDA falls while SCL is high
                    CMD_START: begin
                        case (phase)
                            2'd0: begin
                                scl_low <= 1'b1;
                                sda_low <= 1'b0;
                            end
                            2'd1: scl_low <= 1'b0;
                            2'd2: sda_low <= 1'b1;
                            2'd3: scl_low <= 1'b1;
                        endcase
                    end

                    // stop: SDA rises while SCL is high
                    CMD_STOP: begin
                        case (phase)
                            2'd0: begin
                                scl_low <= 1'b1;
                                sda_low <= 1'b1;
                            end
                            2'd1: scl_low <= 1'b0;
                            2'd2: sda_low <= 1'b0;
                            2'd3: ;  // bus is idle now
                        endcase
                    end

                    CMD_WRITE: begin
                        case (phase)
                            2'd0: begin
                                scl_low <= 1'b1;
                                // put the data bit out, or let go of SDA for the ack
                                if (bitn == 4'd8) begin
                                    sda_low <= 1'b0;
                                end else begin
                                    sda_low <= ~sh[7];
                                end
                            end
                            2'd1: scl_low <= 1'b0;
                            2'd2: begin
                                // 0 means the slave ACKed
                                if (bitn == 4'd8) begin
                                    ack_got <= sda_s;
                                end
                            end
                            2'd3: begin
                                scl_low <= 1'b1;
                                sh <= {sh[6:0], 1'b0};
                            end
                        endcase
                    end

                    CMD_READ: begin
                        case (phase)
                            2'd0: begin
                                scl_low <= 1'b1;
                                // let go of SDA, or send our ACK/NACK
                                if (bitn == 4'd8) begin
                                    sda_low <= ~ack_tx;
                                end else begin
                                    sda_low <= 1'b0;
                                end
                            end
                            2'd1: scl_low <= 1'b0;
                            2'd2: begin
                                // sample while SCL is high
                                if (bitn != 4'd8) begin
                                    sh <= {sh[6:0], sda_s};
                                end
                            end
                            2'd3: scl_low <= 1'b1;
                        endcase
                    end
                endcase

                // next quarter, and next bit after quarter 3
                phase <= phase + 1'b1;

                if (phase == 2'd3) begin
                    if (cur_cmd == CMD_START || cur_cmd == CMD_STOP || bitn == 4'd8) begin
                        busy <= 1'b0;
                        done <= 1'b1;
                        if (cur_cmd == CMD_READ) begin
                            dout <= sh;
                        end
                    end else begin
                        bitn <= bitn + 1'b1;
                    end
                end
            end
        end
    end

endmodule
