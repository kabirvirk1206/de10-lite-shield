// tb_b2_tmp75.sv
// Runs b2_tmp75 against a simple behavioural model of the TMP75.
`timescale 1ns/1ps

module tb_b2_tmp75;

    // set SLAVE_ADDR to 7'h49 to test the NACK path
    parameter logic [6:0] SLAVE_ADDR = 7'h48;

    // raw 0x174 = 372 -> 23.25 C
    parameter logic [7:0] T_MSB = 8'h17;
    parameter logic [7:0] T_LSB = 8'h40;

    // 50 MHz clock
    logic clk = 0;
    logic rst_n = 0;
    always #10 clk = ~clk;

    // tri1 = pull-ups, like the resistors on the shield
    tri1 [15:0] aio;

    logic [9:0] sw = 10'd0;
    logic [9:0] ledr;
    logic [7:0] hex0;
    logic [7:0] hex1;
    logic [7:0] hex2;
    logic [7:0] hex3;
    logic [7:0] hex4;
    logic [7:0] hex5;

    // short timings so the sim doesn't take forever
    b2_tmp75 #(
        .QTR         (4),
        .INIT_WAIT   (20),
        .WAIT_CYCLES (2000)
    ) dut (
        .max10_clk1_50 (clk),
        .sw            (sw),
        .key           ({1'b1, rst_n}),
        .ledr          (ledr),
        .hex0          (hex0),
        .hex1          (hex1),
        .hex2          (hex2),
        .hex3          (hex3),
        .hex4          (hex4),
        .hex5          (hex5),
        .arduino_io    (aio)
    );

    wire sda = aio[14];
    wire scl = aio[15];

    // ------------------------------------------------------------
    // TMP75 model
    // ------------------------------------------------------------
    logic slave_low = 0;
    assign aio[14] = slave_low ? 1'b0 : 1'bz;

    integer bitcnt = 0;
    integer rbit = 0;
    integer rbyte = 0;
    integer wbyte = 0;

    logic [7:0] sh = 0;
    logic [7:0] txb = 0;
    logic [7:0] ptr = 8'hFF;
    logic [7:0] cfg = 8'h00;

    logic addr_phase = 0;
    logic selected = 0;
    logic rw = 0;
    logic reading = 0;

    integer starts = 0;
    integer stops = 0;
    integer reads_done = 0;

    // START: SDA falls while SCL is high
    always @(negedge sda) begin
        if (scl === 1'b1) begin
            starts++;
            bitcnt = 0;
            addr_phase = 1;
            selected = 0;
            reading = 0;
            slave_low = 0;
            wbyte = 0;
        end
    end

    // STOP: SDA rises while SCL is high
    always @(posedge sda) begin
        if (scl === 1'b1) begin
            stops++;
            selected = 0;
            reading = 0;
            slave_low = 0;
        end
    end

    // sample on SCL rising
    always @(posedge scl) begin
        if (!reading && bitcnt < 8) begin
            sh = {sh[6:0], sda};
            bitcnt++;
        end else if (reading && rbit == 9) begin
            if (sda === 1'b0) begin
                // master ACKed, send the next byte
                rbit = 10;
            end else begin
                // master NACKed, read is done
                rbit = 11;
                reading = 0;
                reads_done++;
            end
        end
    end

    // drive SDA on SCL falling
    always @(negedge scl) begin
        if (reading) begin
            if (rbit < 8) begin
                slave_low = ~txb[7 - rbit];
                rbit++;
            end else if (rbit == 8) begin
                // let go for the master's ack
                slave_low = 0;
                rbit = 9;
            end else if (rbit == 10) begin
                rbyte++;
                if (rbyte == 1) begin
                    txb = T_LSB;
                end else begin
                    txb = 8'hFF;
                end
                slave_low = ~txb[7];
                rbit = 1;
            end
        end else if (bitcnt == 8) begin
            if (addr_phase) begin
                addr_phase = 0;
                rw = sh[0];
                selected = (sh[7:1] == SLAVE_ADDR);
                // only ACK our own address
                slave_low = selected;
            end else if (selected) begin
                // first byte is the pointer, the next one goes into config
                if (wbyte == 0) begin
                    ptr = sh;
                end else if (ptr == 8'h01) begin
                    cfg = sh;
                end
                wbyte++;
                slave_low = 1;
            end
            bitcnt = 9;
        end else if (bitcnt == 9) begin
            slave_low = 0;
            bitcnt = 0;
            // address was a read, start sending data
            if (selected && rw) begin
                reading = 1;
                rbyte = 0;
                if (ptr == 8'h00) begin
                    txb = T_MSB;
                end else begin
                    txb = cfg;
                end
                slave_low = ~txb[7];
                rbit = 1;
            end
        end
    end

    // ------------------------------------------------------------
    // checks
    // ------------------------------------------------------------

    // turns a 7-seg pattern back into a digit
    function automatic [3:0] seg2val(input [6:0] s);
        case (s)
            7'b1000000: seg2val = 0;
            7'b1111001: seg2val = 1;
            7'b0100100: seg2val = 2;
            7'b0110000: seg2val = 3;
            7'b0011001: seg2val = 4;
            7'b0010010: seg2val = 5;
            7'b0000010: seg2val = 6;
            7'b1111000: seg2val = 7;
            7'b0000000: seg2val = 8;
            7'b0010000: seg2val = 9;
            7'b1000110: seg2val = 4'hC;
            default:    seg2val = 4'hF;
        endcase
    endfunction

    integer errors = 0;

    initial begin
        #200 rst_n = 1;

        // wait for two full reads (or give up after 5 ms)
        while (reads_done < 2 && $time < 5_000_000) begin
            @(posedge clk);
        end
        repeat (20) @(posedge clk);

        $display("starts=%0d stops=%0d reads=%0d ptr=%02h cfg=%02h", starts, stops, reads_done, ptr, cfg);
        $display("temp_raw=%03h valid=%0b nack_err=%0b", dut.temp_raw, ledr[2], ledr[0]);

        if (SLAVE_ADDR == 7'h48) begin
            if (cfg !== 8'h60) begin
                errors++;
                $display("FAIL cfg");
            end
            if (dut.temp_raw !== 12'h174) begin
                errors++;
                $display("FAIL temp_raw");
            end
            if (ledr[0] !== 1'b0) begin
                errors++;
                $display("FAIL unexpected NACK");
            end
            if (ledr[2] !== 1'b1) begin
                errors++;
                $display("FAIL not valid");
            end

            // should show 23.2 C with the decimal point on HEX2
            $display("HEX: %0d %0d. %0d %0h", seg2val(hex3[6:0]), seg2val(hex2[6:0]), seg2val(hex1[6:0]), seg2val(hex0[6:0]));
            if (seg2val(hex3[6:0]) != 2 || seg2val(hex2[6:0]) != 3 || seg2val(hex1[6:0]) != 2 ||
                seg2val(hex0[6:0]) != 4'hC || hex2[7] !== 1'b0) begin
                errors++;
                $display("FAIL display");
            end

            // raw mode
            sw[0] = 1;
            repeat (5) @(posedge clk);
            $display("RAW: %0h%0h %0h%0h", seg2val(hex3[6:0]), seg2val(hex2[6:0]), seg2val(hex1[6:0]), seg2val(hex0[6:0]));
        end else begin
            if (ledr[0] !== 1'b1) begin
                errors++;
                $display("FAIL NACK not flagged");
            end
        end

        if (errors == 0) begin
            $display("PASS");
        end else begin
            $display("FAILED (%0d)", errors);
        end

        $finish;
    end

endmodule
