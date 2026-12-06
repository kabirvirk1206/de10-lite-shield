// tb_b2_tmp75.sv : simulates b2_tmp75 against a behavioural TMP75 model.
`timescale 1ns/1ps
module tb_b2_tmp75;
    parameter logic [6:0] SLAVE_ADDR = 7'h48;           // set to 7'h49 to test the NACK path
    parameter logic [7:0] T_MSB = 8'h17, T_LSB = 8'h40; // raw 0x174 = 372 -> 23.25 C

    logic clk = 0, rst_n = 0;
    always #10 clk = ~clk;                               // 50 MHz

    tri1 [15:0] aio;                                     // tri1 = pull-ups, like the shield's resistors
    logic [9:0] sw = 10'd0, ledr;
    logic [7:0] hex0, hex1, hex2, hex3, hex4, hex5;

    b2_tmp75 #(.QTR(4), .INIT_WAIT(20), .WAIT_CYCLES(2000)) dut (
        .max10_clk1_50(clk), .sw(sw), .key({1'b1, rst_n}), .ledr(ledr),
        .hex0(hex0), .hex1(hex1), .hex2(hex2), .hex3(hex3), .hex4(hex4), .hex5(hex5),
        .arduino_io(aio)
    );

    wire sda = aio[14];
    wire scl = aio[15];

    // ---------------- TMP75 model ----------------
    logic slave_low = 0;
    assign aio[14] = slave_low ? 1'b0 : 1'bz;

    integer bitcnt = 0, rbit = 0, rbyte = 0, wbyte = 0;
    logic [7:0] sh = 0, txb = 0, ptr = 8'hFF, cfg = 8'h00;
    logic addr_phase = 0, selected = 0, rw = 0, reading = 0;
    integer starts = 0, stops = 0, reads_done = 0;

    always @(negedge sda) if (scl === 1'b1) begin        // START
        starts++; bitcnt = 0; addr_phase = 1; selected = 0; reading = 0; slave_low = 0; wbyte = 0;
    end
    always @(posedge sda) if (scl === 1'b1) begin        // STOP
        stops++; selected = 0; reading = 0; slave_low = 0;
    end

    always @(posedge scl) begin
        if (!reading && bitcnt < 8) begin sh = {sh[6:0], sda}; bitcnt++; end
        else if (reading && rbit == 9) begin
            if (sda === 1'b0) rbit = 10;                          // master ACK -> send next byte
            else begin rbit = 11; reading = 0; reads_done++; end  // NACK -> done
        end
    end

    always @(negedge scl) begin
        if (reading) begin
            if (rbit < 8)        begin slave_low = ~txb[7 - rbit]; rbit++; end
            else if (rbit == 8)  begin slave_low = 0; rbit = 9; end
            else if (rbit == 10) begin rbyte++; txb = (rbyte == 1) ? T_LSB : 8'hFF;
                                       slave_low = ~txb[7]; rbit = 1; end
        end else if (bitcnt == 8) begin
            if (addr_phase) begin
                addr_phase = 0; rw = sh[0]; selected = (sh[7:1] == SLAVE_ADDR);
                slave_low = selected;                             // ACK only our address
            end else if (selected) begin
                if (wbyte == 0) ptr = sh; else if (ptr == 8'h01) cfg = sh;
                wbyte++; slave_low = 1;
            end
            bitcnt = 9;
        end else if (bitcnt == 9) begin
            slave_low = 0; bitcnt = 0;
            if (selected && rw) begin                             // start returning data
                reading = 1; rbyte = 0; txb = (ptr == 8'h00) ? T_MSB : cfg;
                slave_low = ~txb[7]; rbit = 1;
            end
        end
    end

    // ---------------- checks ----------------
    function automatic [3:0] seg2val(input [6:0] s);
        case (s)
            7'b1000000: seg2val = 0; 7'b1111001: seg2val = 1; 7'b0100100: seg2val = 2;
            7'b0110000: seg2val = 3; 7'b0011001: seg2val = 4; 7'b0010010: seg2val = 5;
            7'b0000010: seg2val = 6; 7'b1111000: seg2val = 7; 7'b0000000: seg2val = 8;
            7'b0010000: seg2val = 9; 7'b1000110: seg2val = 4'hC; default: seg2val = 4'hF;
        endcase
    endfunction

    integer errors = 0;
    initial begin
        #200 rst_n = 1;
        while (reads_done < 2 && $time < 5_000_000) @(posedge clk);
        repeat (20) @(posedge clk);
        $display("starts=%0d stops=%0d reads=%0d ptr=%02h cfg=%02h", starts, stops, reads_done, ptr, cfg);
        $display("temp_raw=%03h valid=%0b nack_err=%0b", dut.temp_raw, ledr[2], ledr[0]);
        if (SLAVE_ADDR == 7'h48) begin
            if (cfg !== 8'h60)            begin errors++; $display("FAIL cfg"); end
            if (dut.temp_raw !== 12'h174) begin errors++; $display("FAIL temp_raw"); end
            if (ledr[0] !== 1'b0)         begin errors++; $display("FAIL unexpected NACK"); end
            if (ledr[2] !== 1'b1)         begin errors++; $display("FAIL not valid"); end
            $display("HEX: %0d %0d. %0d %0h", seg2val(hex3[6:0]), seg2val(hex2[6:0]), seg2val(hex1[6:0]), seg2val(hex0[6:0]));
            if (seg2val(hex3[6:0]) != 2 || seg2val(hex2[6:0]) != 3 || seg2val(hex1[6:0]) != 2 ||
                seg2val(hex0[6:0]) != 4'hC || hex2[7] !== 1'b0) begin errors++; $display("FAIL display"); end
            sw[0] = 1; repeat (5) @(posedge clk);
            $display("RAW: %0h%0h %0h%0h", seg2val(hex3[6:0]), seg2val(hex2[6:0]), seg2val(hex1[6:0]), seg2val(hex0[6:0]));
        end else begin
            if (ledr[0] !== 1'b1) begin errors++; $display("FAIL NACK not flagged"); end
        end
        if (errors == 0) $display("PASS"); else $display("FAILED (%0d)", errors);
        $finish;
    end
endmodule
