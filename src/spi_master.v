`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 12:38:50 PM
// Design Name: 
// Module Name: spi_master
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


module spi_master #(
    parameter CLK_FREQ = 100_000_000,
    parameter SPI_FREQ = 1_000_000
)(
    input wire clk,
    input wire reset,
    input wire start,
    input wire [7:0] tx_data,

    output reg [7:0] rx_data,
    output reg busy,
    output reg done,

    output reg sclk,
    output reg mosi,
    input wire miso
);

// SPI clock timing
localparam HALF_PERIOD = CLK_FREQ / (2 * SPI_FREQ);

reg [31:0] clk_counter;

// Internal registers
reg [2:0] bit_counter;
reg [7:0] tx_shift;
reg [7:0] rx_shift;

localparam IDLE = 3'b000;
localparam LOAD = 3'b001;
localparam TRANSFER_HIGH = 3'b010;
localparam TRANSFER_LOW = 3'b011;
localparam DONE = 3'b100;

reg [2:0] state;

// Sequential logic
// Sequential logic
always @(posedge clk) begin
    if (reset) begin
        state       <= IDLE;
        clk_counter <= 0;
        bit_counter <= 0;
        tx_shift    <= 0;
        rx_shift    <= 0;
        rx_data     <= 0;
        busy        <= 0;
        done        <= 0;
        sclk        <= 0;
        mosi        <= 0;
    end
    else begin
        done <= 0;

        case (state)

            IDLE: begin
                busy <= 0;
                sclk <= 0;
                clk_counter <= 0;
                bit_counter <= 0;

                if (start) begin
                    tx_shift <= tx_data;
                    busy <= 1;
                    state <= LOAD;
                end
            end

            LOAD: begin
                mosi <= tx_shift[7];
                rx_shift <= 0;
                clk_counter <= 0;
                bit_counter <= 0;
                sclk <= 0;
                state <= TRANSFER_HIGH;
            end
            TRANSFER_HIGH: begin
            if (clk_counter == HALF_PERIOD - 1) begin
            clk_counter <= 0;
            sclk <= 1;
            rx_shift <= {rx_shift[6:0], miso};
            state <= TRANSFER_LOW;
    end
    else begin
        clk_counter <= clk_counter + 1;
    end
end
TRANSFER_LOW: begin
    if (clk_counter == HALF_PERIOD - 1) begin
        clk_counter <= 0;
        sclk <= 0;

        if (bit_counter == 7) begin
            state <= DONE;
        end
        else begin
            bit_counter <= bit_counter + 1;
            tx_shift <= {tx_shift[6:0], 1'b0};
            mosi <= tx_shift[6];
            state <= TRANSFER_HIGH;
        end
    end
    else begin
        clk_counter <= clk_counter + 1;
    end
end
DONE: begin
    rx_data <= rx_shift;
    busy <= 0;
    done <= 1;
    state <= IDLE;
end

default: begin
    state <= IDLE;
    sclk <= 0;
    busy <= 0;
    done <= 0;
end

        endcase
    end
end

endmodule
