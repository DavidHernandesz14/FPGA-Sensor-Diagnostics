`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 07:07:40 PM
// Design Name: 
// Module Name: uart_tx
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


module uart_tx #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD_RATE = 115200
)(
    input wire clk,
    input wire reset,

    // Transmission interface
    input wire start,
    input wire [7:0] tx_data,

    // Status outputs
    output reg busy,
    output reg done,

    // UART output
    output reg tx
);

// Clock divider
localparam CLKS_PER_BIT = CLK_FREQ / BAUD_RATE;

// FSM states
localparam IDLE      = 3'd0;
localparam START_BIT = 3'd1;
localparam DATA_BITS = 3'd2;
localparam STOP_BIT  = 3'd3;

// Internal registers
reg [2:0] state;
reg [31:0] clk_counter;
reg [2:0] bit_index;
reg [7:0] tx_buffer;

// Sequential logic
always @(posedge clk) begin

    if (reset) begin

        state       <= IDLE;
        clk_counter <= 0;
        bit_index   <= 0;
        tx_buffer   <= 0;

        tx   <= 1;
        busy <= 0;
        done <= 0;

    end
    else begin

        done <= 0;

        case (state)

            IDLE: begin

                tx <= 1;
                busy <= 0;
                clk_counter <= 0;
                bit_index <= 0;

                if (start) begin

                    tx_buffer <= tx_data;
                    busy <= 1;
                    tx <= 0;
                    state <= START_BIT;

                end

            end

            START_BIT: begin

                if (clk_counter == CLKS_PER_BIT - 1) begin

                    clk_counter <= 0;
                    tx <= tx_buffer[0];
                    state <= DATA_BITS;

                end
                else
                    clk_counter <= clk_counter + 1;

            end

            DATA_BITS: begin

                if (clk_counter == CLKS_PER_BIT - 1) begin

                    clk_counter <= 0;

                    if (bit_index == 7) begin

                        tx <= 1;
                        state <= STOP_BIT;

                    end
                    else begin

                        bit_index <= bit_index + 1;
                        tx <= tx_buffer[bit_index + 1];

                    end

                end
                else
                    clk_counter <= clk_counter + 1;

            end

            STOP_BIT: begin

                if (clk_counter == CLKS_PER_BIT - 1) begin

                    clk_counter <= 0;
                    busy <= 0;
                    done <= 1;
                    state <= IDLE;

                end
                else
                    clk_counter <= clk_counter + 1;

            end

            default: begin

                state <= IDLE;
                tx <= 1;
                busy <= 0;

            end

        endcase

    end

end

endmodule
