`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 07:20:48 PM
// Design Name: 
// Module Name: packet_formatter
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module packet_formatter (
    input wire clk,
    input wire reset,

    // FIFO interface
    input wire fifo_empty,
    input wire [127:0] fifo_data,
    input wire fifo_read_valid,
    output reg fifo_read_en,

    // UART interface
    input wire uart_busy,
    input wire uart_done,
    output reg uart_start,
    output reg [7:0] uart_tx_data,

    // Packet status
    output reg packet_busy,
    output reg packet_done
);

// Packet header
localparam HEADER_1 = 8'hAA;
localparam HEADER_2 = 8'h55;

// FSM states
localparam IDLE       = 3'd0;
localparam READ_FIFO  = 3'd1;
localparam WAIT_FIFO  = 3'd2;
localparam SEND_BYTE  = 3'd3;
localparam WAIT_UART  = 3'd4;
localparam COMPLETE   = 3'd5;

// Internal registers
reg [2:0] state;
reg [4:0] byte_index;
reg [127:0] packet_buffer;
reg [15:0] crc;
reg [7:0] current_byte;

// CRC-16-CCITT calculation
function [15:0] crc16_update;

    input [15:0] crc_in;
    input [7:0] data;

    reg [15:0] crc_temp;
    integer i;

    begin

        crc_temp = crc_in ^ {data, 8'h00};

        for (i = 0; i < 8; i = i + 1) begin

            if (crc_temp[15])
                crc_temp = (crc_temp << 1) ^ 16'h1021;
            else
                crc_temp = crc_temp << 1;

        end

        crc16_update = crc_temp;

    end

endfunction

// Select current transmission byte
always @(*) begin

    case (byte_index)

        0: current_byte = HEADER_1;
        1: current_byte = HEADER_2;

        2:  current_byte = packet_buffer[127:120];
        3:  current_byte = packet_buffer[119:112];
        4:  current_byte = packet_buffer[111:104];
        5:  current_byte = packet_buffer[103:96];
        6:  current_byte = packet_buffer[95:88];
        7:  current_byte = packet_buffer[87:80];

        8:  current_byte = packet_buffer[79:72];
        9:  current_byte = packet_buffer[71:64];
        10: current_byte = packet_buffer[63:56];
        11: current_byte = packet_buffer[55:48];
        12: current_byte = packet_buffer[47:40];
        13: current_byte = packet_buffer[39:32];

        14: current_byte = packet_buffer[31:24];
        15: current_byte = packet_buffer[23:16];

        16: current_byte = packet_buffer[15:8];
        17: current_byte = packet_buffer[7:0];

        18: current_byte = crc[15:8];
        19: current_byte = crc[7:0];

        default: current_byte = 8'h00;

    endcase

end

// Sequential logic
always @(posedge clk) begin

    if (reset) begin

        state <= IDLE;
        byte_index <= 0;
        packet_buffer <= 0;
        crc <= 16'hFFFF;

        fifo_read_en <= 0;

        uart_start <= 0;
        uart_tx_data <= 0;

        packet_busy <= 0;
        packet_done <= 0;

    end
    else begin

        fifo_read_en <= 0;
        uart_start <= 0;
        packet_done <= 0;

        case (state)

            IDLE: begin

                packet_busy <= 0;

                if (!fifo_empty) begin

                    packet_busy <= 1;
                    state <= READ_FIFO;

                end

            end

            READ_FIFO: begin

                fifo_read_en <= 1;
                state <= WAIT_FIFO;

            end

            WAIT_FIFO: begin

                if (fifo_read_valid) begin

                    packet_buffer <= fifo_data;
                    byte_index <= 0;
                    crc <= 16'hFFFF;

                    state <= SEND_BYTE;

                end

            end

            SEND_BYTE: begin

                if (!uart_busy) begin

                    uart_tx_data <= current_byte;
                    uart_start <= 1;

                    // Calculate CRC over payload only
                    if (byte_index >= 2 &&
                        byte_index <= 17)

                        crc <= crc16_update(
                            crc, current_byte
                        );

                    state <= WAIT_UART;

                end

            end

            WAIT_UART: begin

                if (uart_done) begin

                    if (byte_index == 19) begin

                        state <= COMPLETE;

                    end
                    else begin

                        byte_index <= byte_index + 1;
                        state <= SEND_BYTE;

                    end

                end

            end

            COMPLETE: begin

                packet_busy <= 0;
                packet_done <= 1;
                state <= IDLE;

            end

            default: begin

                state <= IDLE;
                packet_busy <= 0;

            end

        endcase

    end

end

endmodule
