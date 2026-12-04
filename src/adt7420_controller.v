`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 06:30:12 PM
// Design Name: 
// Module Name: adt7420_controller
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


module adt7420_controller #(
    parameter STARTUP_DELAY = 30_000_000,
    parameter SAMPLE_DELAY  = 100_000_000
)(
    input wire clk,
    input wire reset,

    // I2C master interface
    output reg i2c_start,
    output reg [2:0] i2c_command,
    output reg [7:0] i2c_tx_data,
    output reg i2c_send_ack,

    input wire [7:0] i2c_rx_data,
    input wire i2c_ack_received,
    input wire i2c_busy,
    input wire i2c_done,

    // Sensor identification
    output reg [7:0] device_id,
    output reg id_valid,

    // Temperature measurement
    output reg signed [15:0] temperature_raw,
    output reg temperature_valid,

    // Diagnostic output
    output reg communication_error
);

// I2C commands
localparam CMD_START = 3'd0;
localparam CMD_STOP  = 3'd1;
localparam CMD_WRITE = 3'd2;
localparam CMD_READ  = 3'd3;

// ADT7420 registers and addresses
localparam ADDR_WRITE   = 8'h96;
localparam ADDR_READ    = 8'h97;
localparam ID_REGISTER  = 8'h0B;
localparam EXPECTED_ID  = 8'hCB;
localparam CONFIG_REG   = 8'h03;
localparam CONFIG_DATA  = 8'h80;
localparam TEMP_REG     = 8'h00;

// Transaction types
localparam READ_ID     = 2'd0;
localparam CONFIGURE   = 2'd1;
localparam READ_TEMP   = 2'd2;

// FSM states
localparam IDLE       = 4'd0;
localparam SEND_CMD   = 4'd1;
localparam WAIT_CMD   = 4'd2;
localparam PROCESS    = 4'd3;
localparam DELAY      = 4'd4;
localparam ERROR_STOP = 4'd5;
localparam WAIT_STOP  = 4'd6;
localparam ERROR      = 4'd7;

// Internal registers
reg [3:0] state;
reg [1:0] transaction;
reg [3:0] step_index;

reg [31:0] delay_counter;
reg [31:0] delay_target;

reg [7:0] temp_high;
reg [7:0] temp_low;

// Sequential logic
always @(posedge clk) begin

    if (reset) begin

        state <= IDLE;
        transaction <= READ_ID;
        step_index <= 0;

        i2c_start <= 0;
        i2c_command <= 0;
        i2c_tx_data <= 0;
        i2c_send_ack <= 0;

        device_id <= 0;
        id_valid <= 0;

        temperature_raw <= 0;
        temperature_valid <= 0;

        temp_high <= 0;
        temp_low <= 0;

        communication_error <= 0;

        delay_counter <= 0;
        delay_target <= 0;

    end
    else begin

        i2c_start <= 0;
        temperature_valid <= 0;

        case (state)

            IDLE: begin

                if (!i2c_busy) begin
                    transaction <= READ_ID;
                    step_index <= 0;
                    state <= SEND_CMD;
                end

            end

            SEND_CMD: begin

                if (!i2c_busy) begin

                    i2c_send_ack <= 0;
                    i2c_tx_data <= 0;

                    case (transaction)

                        // Read device identification
                        READ_ID: begin

                            case (step_index)

                                0: i2c_command <= CMD_START;

                                1: begin
                                    i2c_command <= CMD_WRITE;
                                    i2c_tx_data <= ADDR_WRITE;
                                end

                                2: begin
                                    i2c_command <= CMD_WRITE;
                                    i2c_tx_data <= ID_REGISTER;
                                end

                                3: i2c_command <= CMD_START;

                                4: begin
                                    i2c_command <= CMD_WRITE;
                                    i2c_tx_data <= ADDR_READ;
                                end

                                5: begin
                                    i2c_command <= CMD_READ;
                                    i2c_send_ack <= 0;
                                end

                                6: i2c_command <= CMD_STOP;

                                default:
                                    i2c_command <= CMD_STOP;

                            endcase

                        end

                        // Configure 16-bit resolution
                        CONFIGURE: begin

                            case (step_index)

                                0: i2c_command <= CMD_START;

                                1: begin
                                    i2c_command <= CMD_WRITE;
                                    i2c_tx_data <= ADDR_WRITE;
                                end

                                2: begin
                                    i2c_command <= CMD_WRITE;
                                    i2c_tx_data <= CONFIG_REG;
                                end

                                3: begin
                                    i2c_command <= CMD_WRITE;
                                    i2c_tx_data <= CONFIG_DATA;
                                end

                                4: i2c_command <= CMD_STOP;

                                default:
                                    i2c_command <= CMD_STOP;

                            endcase

                        end

                        // Read temperature measurement
                        READ_TEMP: begin

                            case (step_index)

                                0: i2c_command <= CMD_START;

                                1: begin
                                    i2c_command <= CMD_WRITE;
                                    i2c_tx_data <= ADDR_WRITE;
                                end

                                2: begin
                                    i2c_command <= CMD_WRITE;
                                    i2c_tx_data <= TEMP_REG;
                                end

                                3: i2c_command <= CMD_START;

                                4: begin
                                    i2c_command <= CMD_WRITE;
                                    i2c_tx_data <= ADDR_READ;
                                end

                                5: begin
                                    i2c_command <= CMD_READ;
                                    i2c_send_ack <= 1;
                                end

                                6: begin
                                    i2c_command <= CMD_READ;
                                    i2c_send_ack <= 0;
                                end

                                7: i2c_command <= CMD_STOP;

                                default:
                                    i2c_command <= CMD_STOP;

                            endcase

                        end

                        default:
                            i2c_command <= CMD_STOP;

                    endcase

                    i2c_start <= 1;
                    state <= WAIT_CMD;

                end

            end

            WAIT_CMD: begin

                if (i2c_done) begin

                    // Check slave acknowledgment
                    if (i2c_command == CMD_WRITE &&
                        !i2c_ack_received) begin

                        communication_error <= 1;
                        state <= ERROR_STOP;

                    end
                    else begin

                        // Capture device identification
                        if (transaction == READ_ID &&
                            step_index == 5)
                            device_id <= i2c_rx_data;

                        // Capture temperature bytes
                        if (transaction == READ_TEMP) begin

                            if (step_index == 5)
                                temp_high <= i2c_rx_data;

                            if (step_index == 6)
                                temp_low <= i2c_rx_data;

                        end

                        // Check transaction completion
                        if ((transaction == READ_ID &&
                             step_index == 6) ||

                            (transaction == CONFIGURE &&
                             step_index == 4) ||

                            (transaction == READ_TEMP &&
                             step_index == 7)) begin

                            state <= PROCESS;

                        end
                        else begin

                            step_index <= step_index + 1;
                            state <= SEND_CMD;

                        end

                    end

                end

            end

            PROCESS: begin

                step_index <= 0;
                delay_counter <= 0;

                case (transaction)

                    READ_ID: begin

                        if (device_id == EXPECTED_ID) begin

                            id_valid <= 1;
                            transaction <= CONFIGURE;
                            state <= SEND_CMD;

                        end
                        else begin

                            id_valid <= 0;
                            state <= ERROR;

                        end

                    end

                    CONFIGURE: begin

                        transaction <= READ_TEMP;
                        delay_target <= STARTUP_DELAY;
                        state <= DELAY;

                    end

                    READ_TEMP: begin

                        temperature_raw <= {temp_high,
                                            temp_low};

                        temperature_valid <= 1;

                        delay_target <= SAMPLE_DELAY;
                        state <= DELAY;

                    end

                    default: state <= ERROR;

                endcase

            end

            DELAY: begin

                if (delay_counter >= delay_target - 1) begin

                    delay_counter <= 0;
                    step_index <= 0;
                    state <= SEND_CMD;

                end
                else begin

                    delay_counter <= delay_counter + 1;

                end

            end

            ERROR_STOP: begin

                if (!i2c_busy) begin

                    i2c_command <= CMD_STOP;
                    i2c_start <= 1;
                    state <= WAIT_STOP;

                end

            end

            WAIT_STOP: begin

                if (i2c_done)
                    state <= ERROR;

            end

            ERROR: begin

                state <= ERROR;

            end

            default: state <= IDLE;

        endcase

    end

end

endmodule
