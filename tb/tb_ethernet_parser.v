`timescale 1ns / 1ps

module tb_ethernet_parser();

    reg clk;
    reg rst_n;
    reg [7:0] data_in;
    reg valid_in;
    reg last_in;

    wire [47:0] dest_mac;
    wire [47:0] src_mac;
    wire [15:0] ethertype;
    wire [7:0] payload_data_out;
    wire payload_valid;
    wire frame_valid;
    wire error_invalid_preamble;

    ethernet_parser uut (
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .last_in(last_in),
        .dest_mac(dest_mac),
        .src_mac(src_mac),
        .ethertype(ethertype),
        .payload_data_out(payload_data_out),
        .payload_valid(payload_valid),
        .frame_valid(frame_valid),
        .error_invalid_preamble(error_invalid_preamble)
    );

    // Clock generation
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // ---------------------------------------------------------------
    // Monitor: frame_valid, payload_valid and error_invalid_preamble are
    // one-cycle pulses, so record them as they happen. Sampling on the
    // falling edge avoids races with the design's rising-edge updates.
    // ---------------------------------------------------------------
    integer frames_seen = 0;
    integer errors_seen = 0;
    integer payload_len = 0;
    reg [63:0] payload = 0;

    reg [47:0] got_dest [0:7];
    reg [47:0] got_src  [0:7];
    reg [15:0] got_type [0:7];
    reg [63:0] got_payload [0:7];
    integer    got_len  [0:7];

    always @(negedge clk) begin
        if (error_invalid_preamble) errors_seen = errors_seen + 1;
        if (payload_valid) begin
            payload = {payload[55:0], payload_data_out};
            payload_len = payload_len + 1;
        end
        if (frame_valid) begin
            got_dest[frames_seen]    = dest_mac;
            got_src[frames_seen]     = src_mac;
            got_type[frames_seen]    = ethertype;
            got_payload[frames_seen] = payload;
            got_len[frames_seen]     = payload_len;
            frames_seen = frames_seen + 1;
            payload     = 0;
            payload_len = 0;
        end
    end

    // ---------------------------------------------------------------
    // Stimulus helpers
    // ---------------------------------------------------------------
    task send_byte;
        input [7:0] b;
        input last;
        begin
            @(posedge clk);
            data_in <= b;
            valid_in <= 1;
            last_in <= last;
        end
    endtask

    integer i;

    // Sends preamble, SFD, header and the lowest `len` bytes of `data`
    task send_frame;
        input [47:0] dest;
        input [47:0] src;
        input [15:0] etype;
        input [63:0] data;
        input integer len;
        begin
            repeat (7) send_byte(8'h55, 0);
            send_byte(8'hD5, 0);
            for (i = 5; i >= 0; i = i - 1) send_byte(dest[i*8 +: 8], 0);
            for (i = 5; i >= 0; i = i - 1) send_byte(src[i*8 +: 8], 0);
            send_byte(etype[15:8], 0);
            send_byte(etype[7:0], 0);
            for (i = len - 1; i >= 0; i = i - 1) send_byte(data[i*8 +: 8], i == 0);
        end
    endtask

    task go_idle;
        begin
            @(posedge clk);
            valid_in <= 0;
            last_in <= 0;
            repeat (5) @(posedge clk);
        end
    endtask

    // ---------------------------------------------------------------
    // Checks
    // ---------------------------------------------------------------
    integer failures = 0;

    task check;
        input ok;
        input [40*8-1:0] name;
        begin
            if (ok) $display("  PASS: %0s", name);
            else begin
                $display("  FAIL: %0s", name);
                failures = failures + 1;
            end
        end
    endtask

    task check_frame;
        input integer n;
        input [47:0] dest;
        input [47:0] src;
        input [15:0] etype;
        input [63:0] data;
        input integer len;
        begin
            $display("  Frame %0d: dest=%h src=%h type=%h payload=%0d byte(s)",
                     n, got_dest[n], got_src[n], got_type[n], got_len[n]);
            check(got_dest[n] === dest, "destination MAC");
            check(got_src[n] === src, "source MAC");
            check(got_type[n] === etype, "EtherType");
            check(got_len[n] == len && got_payload[n] === data, "payload");
        end
    endtask

    initial begin
        rst_n = 0;
        data_in = 0;
        valid_in = 0;
        last_in = 0;

        #20 rst_n = 1;

        $display("Test 1: valid frame");
        send_frame(48'hAABBCCDDEEFF, 48'h112233445566, 16'h0800, 64'hDEADBE, 3);
        go_idle;
        check(frames_seen == 1, "one frame reported");
        check(errors_seen == 0, "no preamble error");
        check_frame(0, 48'hAABBCCDDEEFF, 48'h112233445566, 16'h0800, 64'hDEADBE, 3);

        $display("Test 2: invalid preamble");
        send_byte(8'h55, 0);
        send_byte(8'h55, 0);
        send_byte(8'hAA, 0); // Invalid byte in preamble
        go_idle;
        check(errors_seen == 1, "preamble error reported");
        check(frames_seen == 1, "bad frame not reported");

        $display("Test 3: back-to-back frames");
        send_frame(48'h123456789ABC, 48'hFFFFFFFFFFFF, 16'h0806, 64'hA1B2, 2);
        send_frame(48'h111111111111, 48'h222222222222, 16'h0800, 64'h42, 1);
        go_idle;
        check(frames_seen == 3, "both frames reported");
        check(errors_seen == 1, "no new preamble error");
        check_frame(1, 48'h123456789ABC, 48'hFFFFFFFFFFFF, 16'h0806, 64'hA1B2, 2);
        check_frame(2, 48'h111111111111, 48'h222222222222, 16'h0800, 64'h42, 1);

        if (failures == 0) $display("ALL TESTS PASSED");
        else $display("%0d CHECK(S) FAILED", failures);
        $finish;
    end

endmodule
