// i2c_master.sv : byte-level I2C master (no clock stretching, single master)
// One command at a time: pulse `go` with `cmd`, wait for `done`.
//   CMD_START : (repeated) START
//   CMD_STOP  : STOP
//   CMD_WRITE : send din (MSB first), ack_got = 0 if the slave ACKed
//   CMD_READ  : read a byte into dout, then send ack_send (0 = ACK, 1 = NACK)
// Each SCL period = 4 quarters of QTR clocks. QTR = 125 at 50 MHz -> 100 kHz.
// Lines are open-drain: *_low = 1 pulls the line low, 0 releases it (pull-up makes it 1).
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
    input  logic       sda_in          // raw pin, synchronized here
);
    localparam logic [1:0] CMD_START = 2'd0, CMD_STOP = 2'd1,
                           CMD_WRITE = 2'd2, CMD_READ = 2'd3;

    // 2-FF synchronizer: SDA comes from outside this clock domain
    logic sda_meta, sda_s;
    always_ff @(posedge clk) begin
        sda_meta <= sda_in;
        sda_s    <= sda_meta;
    end

    // quarter-period tick
    logic [$clog2(QTR)-1:0] qcnt;
    logic                   qtick;
    assign qtick = busy && (qcnt == QTR-1);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n)     qcnt <= '0;
        else if (!busy) qcnt <= '0;
        else if (qtick) qcnt <= '0;
        else            qcnt <= qcnt + 1'b1;
    end

    logic [1:0] cur_cmd;
    logic [1:0] phase;      // 0..3 within one SCL period
    logic [3:0] bitn;       // 0..7 data bits, 8 = ack bit
    logic [7:0] sh;
    logic       ack_tx;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            busy <= 1'b0; done <= 1'b0;
            sda_low <= 1'b0; scl_low <= 1'b0;
            phase <= '0; bitn <= '0; sh <= '0; dout <= '0;
            ack_got <= 1'b1; ack_tx <= 1'b1; cur_cmd <= CMD_START;
        end else begin
            done <= 1'b0;
            if (!busy) begin
                if (go) begin
                    busy <= 1'b1; cur_cmd <= cmd; sh <= din; ack_tx <= ack_send;
                    phase <= '0; bitn <= '0;
                end
            end else if (qtick) begin
                // ---- what the lines do in this quarter ----
                unique case (cur_cmd)
                    CMD_START: unique case (phase)
                        2'd0: begin scl_low <= 1'b1; sda_low <= 1'b0; end // SCL low, release SDA
                        2'd1: scl_low <= 1'b0;                             // SCL high
                        2'd2: sda_low <= 1'b1;                             // SDA falls: START
                        2'd3: scl_low <= 1'b1;                             // SCL low
                    endcase
                    CMD_STOP: unique case (phase)
                        2'd0: begin scl_low <= 1'b1; sda_low <= 1'b1; end
                        2'd1: scl_low <= 1'b0;                             // SCL high
                        2'd2: sda_low <= 1'b0;                             // SDA rises: STOP
                        2'd3: ;                                            // bus idle
                    endcase
                    CMD_WRITE: unique case (phase)
                        2'd0: begin
                            scl_low <= 1'b1;
                            sda_low <= (bitn == 4'd8) ? 1'b0 : ~sh[7];     // data bit, or release for ACK
                        end
                        2'd1: scl_low <= 1'b0;
                        2'd2: if (bitn == 4'd8) ack_got <= sda_s;          // 0 = slave ACKed
                        2'd3: begin scl_low <= 1'b1; sh <= {sh[6:0], 1'b0}; end
                    endcase
                    CMD_READ: unique case (phase)
                        2'd0: begin
                            scl_low <= 1'b1;
                            sda_low <= (bitn == 4'd8) ? ~ack_tx : 1'b0;    // release, or send ACK/NACK
                        end
                        2'd1: scl_low <= 1'b0;
                        2'd2: if (bitn != 4'd8) sh <= {sh[6:0], sda_s};    // sample while SCL high
                        2'd3: scl_low <= 1'b1;
                    endcase
                endcase

                // ---- advance ----
                phase <= phase + 1'b1;
                if (phase == 2'd3) begin
                    if (cur_cmd == CMD_START || cur_cmd == CMD_STOP || bitn == 4'd8) begin
                        busy <= 1'b0;
                        done <= 1'b1;
                        if (cur_cmd == CMD_READ) dout <= sh;
                    end else begin
                        bitn <= bitn + 1'b1;
                    end
                end
            end
        end
    end
endmodule
