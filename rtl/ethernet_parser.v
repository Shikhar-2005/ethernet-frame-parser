`timescale 1ns / 1ps

module ethernet_parser (
    input wire clk,
    input wire rst_n,
    input wire [7:0] data_in,
    input wire valid_in,
    input wire last_in, // Optional, can be used for end of payload
    
    output reg [47:0] dest_mac,
    output reg [47:0] src_mac,
    output reg [15:0] ethertype,
    output reg [7:0] payload_data_out,
    output reg payload_valid,
    
    output reg frame_valid,
    output reg error_invalid_preamble
);

    // State definitions
    localparam IDLE = 3'd0;
    localparam PREAMBLE = 3'd1;
    localparam SFD = 3'd2;
    localparam HEADER = 3'd3;
    localparam PAYLOAD = 3'd4;
    localparam DONE = 3'd5;

    reg [2:0] state, next_state;
    reg [10:0] byte_count;

    // Sequential logic for state and byte counter
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            byte_count <= 0;
        end else if (valid_in) begin
            state <= next_state;
            if (state != next_state) begin
                // The byte that ends one state is already counted for PREAMBLE,
                // but HEADER starts with the next byte, so it counts from 0.
                byte_count <= (next_state == HEADER) ? 11'd0 : 11'd1;
            end else begin
                byte_count <= byte_count + 1;
            end
        end else if (state == DONE) begin
            state <= IDLE;
        end
    end

    // Next state logic
    always @(*) begin
        next_state = state;
        if (valid_in) begin
            case (state)
                IDLE: begin
                    if (data_in == 8'h55) next_state = PREAMBLE;
                end
                PREAMBLE: begin
                    if (data_in == 8'h55) begin
                        if (byte_count == 6) next_state = SFD;
                    end else if (data_in == 8'hD5 && byte_count == 6) begin // Early SFD check
                        next_state = HEADER;
                    end else begin
                        next_state = IDLE;
                    end
                end
                SFD: begin
                    if (data_in == 8'hD5) next_state = HEADER;
                    else next_state = IDLE;
                end
                HEADER: begin
                    if (byte_count == 13) next_state = PAYLOAD;
                end
                PAYLOAD: begin
                    if (last_in) next_state = DONE; // External length/EtherType driven termination condition
                end
                DONE: begin
                    next_state = IDLE;
                end
                default: next_state = IDLE;
            endcase
        end
    end

    // Data extraction
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dest_mac <= 48'd0;
            src_mac <= 48'd0;
            ethertype <= 16'd0;
            payload_data_out <= 8'd0;
            payload_valid <= 1'b0;
            frame_valid <= 1'b0;
            error_invalid_preamble <= 1'b0;
        end else begin
            // Defaults
            payload_valid <= 1'b0;
            frame_valid <= 1'b0;
            error_invalid_preamble <= 1'b0;

            if (valid_in) begin
                case (state)
                    IDLE: begin
                        if (data_in != 8'h55) error_invalid_preamble <= 1'b1;
                    end
                    PREAMBLE: begin
                        if (data_in != 8'h55 && next_state != SFD && next_state != HEADER)
                            error_invalid_preamble <= 1'b1;
                    end
                    HEADER: begin
                        if (byte_count < 6) begin
                            dest_mac <= {dest_mac[39:0], data_in};
                        end else if (byte_count < 12) begin
                            src_mac <= {src_mac[39:0], data_in};
                        end else if (byte_count < 14) begin
                            ethertype <= {ethertype[7:0], data_in};
                        end
                    end
                    PAYLOAD: begin
                        payload_data_out <= data_in;
                        payload_valid <= 1'b1;
                    end
                endcase
            end
            
            if (state == DONE) begin
                frame_valid <= 1'b1;
            end
        end
    end

endmodule
