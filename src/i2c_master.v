`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 06:24:58 PM
// Design Name: 
// Module Name: i2c_master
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


module i2c_master #(
    parameter CLK_FREQ = 100_000_000,
    parameter I2C_FREQ = 100_000
)(
    input wire clk,
    input wire reset,

    // Controller interface
    input wire start,
    input wire [2:0] command,
    input wire [7:0] tx_data,
    input wire send_ack,

    output reg [7:0] rx_data,
    output reg ack_received,
    output reg busy,
    output reg done,

    // Physical I2C interface
    inout wire scl,
    inout wire sda
);

// I2C commands
localparam CMD_START = 3'd0;
localparam CMD_STOP  = 3'd1;
localparam CMD_WRITE = 3'd2;
localparam CMD_READ  = 3'd3;

// Clock divider
localparam QUARTER_PERIOD = CLK_FREQ / (4 * I2C_FREQ);

// Internal registers
reg [31:0] clk_counter;
reg [2:0] active_command;
reg [2:0] phase;
reg [3:0] bit_index;

reg [7:0] tx_buffer;
reg ack_buffer;

reg scl_drive_low;
reg sda_drive_low;

// Open-drain outputs
assign scl = scl_drive_low ? 1'b0 : 1'bz;
assign sda = sda_drive_low ? 1'b0 : 1'bz;

always @(posedge clk) begin

    if (reset) begin

        clk_counter    <= 0;
        active_command <= 0;
        phase          <= 0;
        bit_index      <= 0;

        tx_buffer      <= 0;
        rx_data        <= 0;
        ack_buffer     <= 0;
        ack_received   <= 0;

        scl_drive_low  <= 0;
        sda_drive_low  <= 0;

        busy           <= 0;
        done           <= 0;

    end
    else begin

        done <= 0;

        if (!busy) begin

            clk_counter <= 0;

            if (start) begin

                active_command <= command;
                tx_buffer <= tx_data;
                ack_buffer <= send_ack;

                phase <= 0;
                bit_index <= 0;
                busy <= 1;

                if (command == CMD_WRITE)
                    ack_received <= 0;

                if (command == CMD_READ)
                    rx_data <= 0;

            end

        end
        else begin

            if (clk_counter == QUARTER_PERIOD - 1) begin

                clk_counter <= 0;

                case (active_command)

                    // START or repeated START
                    CMD_START: begin

                        case (phase)

                            0: begin
                                sda_drive_low <= 0;
                                phase <= 1;
                            end

                            1: begin
                                scl_drive_low <= 0;
                                phase <= 2;
                            end

                            2: begin
                                if (scl == 1'b1)
                                    phase <= 3;
                            end

                            3: begin
                                sda_drive_low <= 1;
                                phase <= 4;
                            end

                            4: begin
                                phase <= 5;
                            end

                            5: begin
                                scl_drive_low <= 1;
                                busy <= 0;
                                done <= 1;
                            end

                        endcase

                    end

                    // STOP condition
                    CMD_STOP: begin

                        case (phase)

                            0: begin
                                scl_drive_low <= 1;
                                sda_drive_low <= 1;
                                phase <= 1;
                            end

                            1: begin
                                scl_drive_low <= 0;
                                phase <= 2;
                            end

                            2: begin
                                if (scl == 1'b1)
                                    phase <= 3;
                            end

                            3: begin
                                sda_drive_low <= 0;
                                phase <= 4;
                            end

                            4: begin
                                phase <= 5;
                            end

                            5: begin
                                busy <= 0;
                                done <= 1;
                            end

                        endcase

                    end

                    // Transmit one byte
                    CMD_WRITE: begin

                        case (phase)

                            0: begin

                                scl_drive_low <= 1;

                                if (bit_index < 8)
                                    sda_drive_low <=
                                        ~tx_buffer[7-bit_index];
                                else
                                    sda_drive_low <= 0;

                                phase <= 1;

                            end

                            1: begin
                                scl_drive_low <= 0;
                                phase <= 2;
                            end

                            2: begin

                                if (scl == 1'b1) begin

                                    if (bit_index == 8)
                                        ack_received <= ~sda;

                                    phase <= 3;

                                end

                            end

                            3: begin

                                scl_drive_low <= 1;

                                if (bit_index == 8) begin

                                    busy <= 0;
                                    done <= 1;

                                end
                                else begin

                                    bit_index <= bit_index + 1;
                                    phase <= 0;

                                end

                            end

                        endcase

                    end

                    // Receive one byte
                    CMD_READ: begin

                        case (phase)

                            0: begin

                                scl_drive_low <= 1;

                                if (bit_index < 8)
                                    sda_drive_low <= 0;
                                else
                                    sda_drive_low <= ack_buffer;

                                phase <= 1;

                            end

                            1: begin
                                scl_drive_low <= 0;
                                phase <= 2;
                            end

                            2: begin

                                if (scl == 1'b1) begin

                                    if (bit_index < 8)
                                        rx_data[7-bit_index] <= sda;

                                    phase <= 3;

                                end

                            end

                            3: begin

                                scl_drive_low <= 1;

                                if (bit_index == 8) begin

                                    busy <= 0;
                                    done <= 1;

                                end
                                else begin

                                    bit_index <= bit_index + 1;
                                    phase <= 0;

                                end

                            end

                        endcase

                    end

                    default: begin

                        scl_drive_low <= 0;
                        sda_drive_low <= 0;

                        busy <= 0;
                        done <= 1;

                    end

                endcase

            end
            else begin

                clk_counter <= clk_counter + 1;

            end

        end

    end

end

endmodule
