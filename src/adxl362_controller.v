`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 03:33:35 PM
// Design Name: 
// Module Name: adxl362_controller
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


module adxl362_controller (
    input wire clk,
    input wire reset,

    // SPI interface
    output reg spi_start,
    output reg [7:0] spi_tx_data,
    input wire [7:0] spi_rx_data,
    input wire spi_busy,
    input wire spi_done,

    output reg acl_csn,

    // Sensor identification
    output reg [7:0] device_id,
    output reg id_valid,

    // Acceleration measurements
    output reg signed [15:0] x_data,
    output reg signed [15:0] y_data,
    output reg signed [15:0] z_data,
    output reg data_valid
);

// ADXL362 commands and registers
localparam READ_CMD    = 8'h0B;
localparam WRITE_CMD   = 8'h0A;
localparam DEVID_AD    = 8'h00;
localparam EXPECTED_ID = 8'hAD;
localparam POWER_CTL   = 8'h2D;
localparam MEASURE     = 8'h02;
localparam XDATA_L     = 8'h0E;

// Timing constants (100 MHz clock)
parameter STARTUP_DELAY = 10_000_000;
parameter SAMPLE_DELAY  = 2_000_000;
localparam CS_DELAY      = 100;

// FSM states
localparam IDLE       = 4'd0;
localparam SELECT     = 4'd1;
localparam SEND_BYTE  = 4'd2;
localparam WAIT_BYTE  = 4'd3;
localparam DESELECT   = 4'd4;
localparam PROCESS    = 4'd5;
localparam DELAY      = 4'd6;
localparam ERROR      = 4'd7;

// Transaction types
localparam READ_ID    = 2'd0;
localparam CONFIGURE  = 2'd1;
localparam READ_ACCEL = 2'd2;

reg [3:0] state;
reg [1:0] transaction;
reg [3:0] byte_index;
reg [31:0] delay_counter;
reg [31:0] delay_target;

reg [7:0] x_low, x_high;
reg [7:0] y_low, y_high;
reg [7:0] z_low, z_high;

always @(posedge clk) begin
    if (reset) begin
        state         <= IDLE;
        transaction   <= READ_ID;
        byte_index    <= 0;
        delay_counter <= 0;
        delay_target  <= 0;

        spi_start     <= 0;
        spi_tx_data   <= 0;
        acl_csn       <= 1;

        device_id     <= 0;
        id_valid      <= 0;
        data_valid    <= 0;

        x_data        <= 0;
        y_data        <= 0;
        z_data        <= 0;

        x_low         <= 0;
        x_high        <= 0;
        y_low         <= 0;
        y_high        <= 0;
        z_low         <= 0;
        z_high        <= 0;
    end
    else begin
        spi_start  <= 0;
        data_valid <= 0;

        case (state)

            IDLE: begin
                acl_csn <= 1;
                transaction <= READ_ID;

                if (!spi_busy) begin
                    delay_counter <= 0;
                    delay_target <= CS_DELAY;
                    state <= DELAY;
                end
            end

            SELECT: begin
                acl_csn <= 0;
                byte_index <= 0;
                state <= SEND_BYTE;
            end

            SEND_BYTE: begin
                if (!spi_busy) begin

                    case (transaction)

                        READ_ID: begin
                            case (byte_index)
                                0: spi_tx_data <= READ_CMD;
                                1: spi_tx_data <= DEVID_AD;
                                2: spi_tx_data <= 8'h00;
                                default: spi_tx_data <= 0;
                            endcase
                        end

                        CONFIGURE: begin
                            case (byte_index)
                                0: spi_tx_data <= WRITE_CMD;
                                1: spi_tx_data <= POWER_CTL;
                                2: spi_tx_data <= MEASURE;
                                default: spi_tx_data <= 0;
                            endcase
                        end

                        READ_ACCEL: begin
                            case (byte_index)
                                0: spi_tx_data <= READ_CMD;
                                1: spi_tx_data <= XDATA_L;
                                default: spi_tx_data <= 8'h00;
                            endcase
                        end

                        default: spi_tx_data <= 0;

                    endcase

                    spi_start <= 1;
                    state <= WAIT_BYTE;
                end
            end

            WAIT_BYTE: begin
                if (spi_done) begin

                    if (transaction == READ_ID &&
                        byte_index == 2)
                        device_id <= spi_rx_data;

                    if (transaction == READ_ACCEL) begin
                        case (byte_index)
                            2: x_low  <= spi_rx_data;
                            3: x_high <= spi_rx_data;
                            4: y_low  <= spi_rx_data;
                            5: y_high <= spi_rx_data;
                            6: z_low  <= spi_rx_data;
                            7: z_high <= spi_rx_data;
                        endcase
                    end

                    if ((transaction == READ_ACCEL &&
                         byte_index == 7) ||
                        (transaction != READ_ACCEL &&
                         byte_index == 2)) begin

                        state <= DESELECT;

                    end
                    else begin
                        byte_index <= byte_index + 1;
                        state <= SEND_BYTE;
                    end

                end
            end

            DESELECT: begin
                acl_csn <= 1;
                state <= PROCESS;
            end

            PROCESS: begin
                delay_counter <= 0;

                case (transaction)

                    READ_ID: begin
                        if (device_id == EXPECTED_ID) begin
                            id_valid <= 1;
                            transaction <= CONFIGURE;
                            delay_target <= CS_DELAY;
                            state <= DELAY;
                        end
                        else begin
                            id_valid <= 0;
                            state <= ERROR;
                        end
                    end

                    CONFIGURE: begin
                        transaction <= READ_ACCEL;
                        delay_target <= STARTUP_DELAY;
                        state <= DELAY;
                    end

                    READ_ACCEL: begin
                        x_data <= {x_high, x_low};
                        y_data <= {y_high, y_low};
                        z_data <= {z_high, z_low};

                        data_valid <= 1;

                        delay_target <= SAMPLE_DELAY;
                        state <= DELAY;
                    end

                    default: state <= ERROR;

                endcase
            end

            DELAY: begin
                if (delay_counter >= delay_target - 1) begin
                    delay_counter <= 0;
                    state <= SELECT;
                end
                else begin
                    delay_counter <= delay_counter + 1;
                end
            end

            ERROR: begin
                acl_csn <= 1;
                id_valid <= 0;
                state <= ERROR;
            end

            default: state <= IDLE;

        endcase
    end
end

endmodule
