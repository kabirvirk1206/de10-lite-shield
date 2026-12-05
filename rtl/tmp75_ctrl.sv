// tmp75_ctrl.sv : runs the TMP75 transactions forever
//   once : config  = START, addr+W, 0x01, 0x60, STOP   (0x60 -> 12-bit, 0.0625 C/LSB)
//   once : pointer = START, addr+W, 0x00, STOP         (point at the temperature register)
//   loop : wait, then START, addr+R, MSB (ACK), LSB (NACK), STOP
module tmp75_ctrl #(
    parameter int         QTR         = 125,          // 100 kHz SCL at 50 MHz
    parameter int         INIT_WAIT   = 50_000,       // 1 ms after reset
    parameter int         WAIT_CYCLES = 12_500_000,   // 250 ms between reads
    parameter logic [6:0] ADDR        = 7'h48
) (
    input  logic        clk,
    input  logic        rst_n,
    output logic [11:0] temp_raw,     // signed, 0.0625 C per LSB
    output logic [7:0]  msb,
    output logic [7:0]  lsb,
    output logic        valid,        // a reading has completed
    output logic        nack_err,     // sticky: a write wasn't ACKed
    output logic        busy,
    output logic        sda_low,
    output logic        scl_low,
    input  logic        sda_in
);
    localparam logic [1:0] CMD_START = 2'd0, CMD_STOP = 2'd1,
                           CMD_WRITE = 2'd2, CMD_READ = 2'd3;
    localparam int LAST = 14, LOOP = 9;

    // ---- the transaction script ----
    logic [3:0] step;
    logic       op_wait;
    logic [1:0] op_cmd;
    logic [7:0] op_data;
    logic       op_ack;   // for reads: 0 = ACK, 1 = NACK

    always_comb begin
        op_wait = 1'b0; op_cmd = CMD_START; op_data = 8'h00; op_ack = 1'b1;
        unique case (step)
            4'd0:  op_cmd = CMD_START;
            4'd1:  begin op_cmd = CMD_WRITE; op_data = {ADDR, 1'b0}; end
            4'd2:  begin op_cmd = CMD_WRITE; op_data = 8'h01; end   // pointer = config
            4'd3:  begin op_cmd = CMD_WRITE; op_data = 8'h60; end   // R1:R0 = 11 -> 12-bit
            4'd4:  op_cmd = CMD_STOP;
            4'd5:  op_cmd = CMD_START;
            4'd6:  begin op_cmd = CMD_WRITE; op_data = {ADDR, 1'b0}; end
            4'd7:  begin op_cmd = CMD_WRITE; op_data = 8'h00; end   // pointer = temperature
            4'd8:  op_cmd = CMD_STOP;
            4'd9:  op_wait = 1'b1;
            4'd10: op_cmd = CMD_START;
            4'd11: begin op_cmd = CMD_WRITE; op_data = {ADDR, 1'b1}; end
            4'd12: begin op_cmd = CMD_READ; op_ack = 1'b0; end     // MSB, then ACK
            4'd13: begin op_cmd = CMD_READ; op_ack = 1'b1; end     // LSB, then NACK
            default: op_cmd = CMD_STOP;                            // 14
        endcase
    end

    // ---- byte engine ----
    logic       go, m_done, m_busy, ack_got;
    logic [7:0] dout;

    i2c_master #(.QTR(QTR)) u_i2c (
        .clk(clk), .rst_n(rst_n),
        .go(go), .cmd(op_cmd), .din(op_data), .ack_send(op_ack),
        .dout(dout), .ack_got(ack_got), .busy(m_busy), .done(m_done),
        .sda_low(sda_low), .scl_low(scl_low), .sda_in(sda_in)
    );

    // ---- sequencer ----
    typedef enum logic [1:0] {S_DELAY, S_ISSUE, S_RUN} state_t;
    state_t      state;
    logic [31:0] delay;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_DELAY; delay <= INIT_WAIT; step <= '0; go <= 1'b0;
            msb <= '0; lsb <= '0; temp_raw <= '0; valid <= 1'b0; nack_err <= 1'b0;
        end else begin
            go <= 1'b0;
            unique case (state)
                S_DELAY: if (delay == 0) state <= S_ISSUE;
                         else            delay <= delay - 1;
                S_ISSUE: if (op_wait) begin
                             delay <= WAIT_CYCLES;
                             step  <= step + 1'b1;
                             state <= S_DELAY;
                         end else begin
                             go    <= 1'b1;
                             state <= S_RUN;
                         end
                S_RUN:   if (m_done) begin
                             if (op_cmd == CMD_WRITE && ack_got) nack_err <= 1'b1;
                             if (step == 4'd12) msb <= dout;
                             if (step == 4'd13) lsb <= dout;
                             if (step == LAST) begin
                                 temp_raw <= {msb, lsb[7:4]};
                                 valid    <= 1'b1;
                                 step     <= LOOP;
                             end else begin
                                 step <= step + 1'b1;
                             end
                             state <= S_ISSUE;
                         end
                default: state <= S_DELAY;
            endcase
        end
    end

    assign busy = m_busy;
endmodule
