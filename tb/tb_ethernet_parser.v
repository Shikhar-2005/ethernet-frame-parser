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

    // Task to send a byte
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

    // Test sequence
    initial begin
        rst_n = 0;
        data_in = 0;
        valid_in = 0;
        last_in = 0;
        
        #20 rst_n = 1;
        
        // Test 1: Valid Ethernet Frame
        $display("Sending Valid Frame 1...");
        // Preamble
        repeat(7) send_byte(8'h55, 0);
        // SFD
        send_byte(8'hD5, 0);
        
        // Dest MAC (AA:BB:CC:DD:EE:FF)
        send_byte(8'hAA, 0); send_byte(8'hBB, 0); send_byte(8'hCC, 0);
        send_byte(8'hDD, 0); send_byte(8'hEE, 0); send_byte(8'hFF, 0);
        
        // Src MAC (11:22:33:44:55:66)
        send_byte(8'h11, 0); send_byte(8'h22, 0); send_byte(8'h33, 0);
        send_byte(8'h44, 0); send_byte(8'h55, 0); send_byte(8'h66, 0);
        
        // EtherType (0x0800 for IPv4)
        send_byte(8'h08, 0); send_byte(8'h00, 0);
        
        // Payload (3 bytes for test)
        send_byte(8'hDE, 0); send_byte(8'hAD, 0); send_byte(8'hBE, 1);
        
        // Idle
        @(posedge clk);
        valid_in <= 0;
        last_in <= 0;
        
        #20;
        if (dest_mac == 48'hAABBCCDDEEFF && src_mac == 48'h112233445566 && ethertype == 16'h0800 && frame_valid == 1) begin
            $display("Test 1 Passed: Valid Frame Parsed Successfully.");
        end else begin
            $display("Test 1 Failed! Dest MAC: %h, Src MAC: %h, EtherType: %h", dest_mac, src_mac, ethertype);
        end
        
        // Test 2: Invalid Preamble
        $display("Sending Invalid Preamble Frame...");
        send_byte(8'h55, 0);
        send_byte(8'h55, 0);
        send_byte(8'hAA, 0); // Invalid byte in preamble
        @(posedge clk);
        valid_in <= 0;
        
        #20;
        if (error_invalid_preamble == 1) begin
            $display("Test 2 Passed: Invalid preamble detected correctly.");
        end else begin
            $display("Test 2 Failed!");
        end

        // Test 3: Back-to-back frames
        $display("Sending Back-to-back frames...");
        // Preamble + SFD
        repeat(7) send_byte(8'h55, 0); send_byte(8'hD5, 0);
        // Dest MAC (12:34:56:78:9A:BC)
        send_byte(8'h12, 0); send_byte(8'h34, 0); send_byte(8'h56, 0);
        send_byte(8'h78, 0); send_byte(8'h9A, 0); send_byte(8'hBC, 0);
        // Src MAC (FF:FF:FF:FF:FF:FF)
        repeat(6) send_byte(8'hFF, 0);
        // EtherType (0x0806 for ARP)
        send_byte(8'h08, 0); send_byte(8'h06, 0);
        // Payload
        send_byte(8'hA1, 0); send_byte(8'hB2, 1);

        // Immediately follow with another frame without idle clock cycle
        repeat(7) send_byte(8'h55, 0); send_byte(8'hD5, 0);
        // Dest MAC (11:11:11:11:11:11)
        repeat(6) send_byte(8'h11, 0);
        // Src MAC (22:22:22:22:22:22)
        repeat(6) send_byte(8'h22, 0);
        // EtherType (0x0800)
        send_byte(8'h08, 0); send_byte(8'h00, 0);
        // Payload
        send_byte(8'h42, 1);
        
        @(posedge clk);
        valid_in <= 0;
        last_in <= 0;
        
        #40;
        $display("Test 3 Completed: Back-to-back simulation check waveforms for pass/fail.");
        
        $finish;
    end

endmodule
