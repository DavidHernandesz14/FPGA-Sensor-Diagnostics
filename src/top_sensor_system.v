`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 03:49:45 PM
// Design Name: 
// Module Name: top_sensor_system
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


module top_sensor_system (
    input wire CLK100MHZ,
    input wire CPU_RESETN,

    // Accelerometer interface
    input wire ACL_MISO,
    output wire ACL_MOSI,
    output wire ACL_SCLK,
    output wire ACL_CSN,

    // Temperature sensor interface
    inout wire TMP_SCL,
    inout wire TMP_SDA,

    // UART interface
    output wire UART_RXD_OUT,

    // User interface
    input wire [5:0] SW,
    output wire [15:0] LED
);

// Internal reset
wire reset;
assign reset = ~CPU_RESETN;

// SPI signals
wire spi_start;
wire [7:0] spi_tx_data;
wire [7:0] spi_rx_data;
wire spi_busy;
wire spi_done;

// Accelerometer identification
wire [7:0] device_id;
wire id_valid;

// Raw acceleration
wire signed [15:0] x_data;
wire signed [15:0] y_data;
wire signed [15:0] z_data;
wire data_valid;

// Filtered acceleration
wire signed [15:0] x_filtered;
wire signed [15:0] y_filtered;
wire signed [15:0] z_filtered;

wire x_filter_valid;
wire y_filter_valid;
wire z_filter_valid;

// Motion diagnostics
wire stationary;
wire motion_detected;
wire vibration_detected;
wire [18:0] activity_level;
wire diagnostic_valid;
wire [11:0] activity_display;

// I2C signals
wire i2c_start;
wire [2:0] i2c_command;
wire [7:0] i2c_tx_data;
wire i2c_send_ack;

wire [7:0] i2c_rx_data;
wire i2c_ack_received;
wire i2c_busy;
wire i2c_done;

// Temperature sensor signals
wire [7:0] temp_device_id;
wire temp_id_valid;
wire signed [15:0] temperature_raw;
wire temperature_valid;
wire communication_error;

// FIFO signals
wire [127:0] fifo_data_in;
wire [127:0] fifo_data_out;

wire fifo_write_en;
wire fifo_read_en;
wire fifo_read_valid;

wire fifo_full;
wire fifo_empty;
wire fifo_overflow;
wire fifo_underflow;
wire [4:0] fifo_count;

// UART signals
wire uart_start;
wire [7:0] uart_tx_data;
wire uart_busy;
wire uart_done;

// Packet formatter signals
wire packet_busy;
wire packet_done;

// Packet information
reg [7:0] sequence_number;
wire [7:0] diagnostic_flags;

reg packet_sample_valid;
reg temperature_ready;
reg overflow_latched;

reg [15:0] led_display;
reg [15:0] frozen_display;

reg freeze_sync1;
reg freeze_sync2;

// SPI master
spi_master #(
    .CLK_FREQ(100_000_000),
    .SPI_FREQ(1_000_000)
) spi_inst (
    .clk(CLK100MHZ),
    .reset(reset),
    .start(spi_start),
    .tx_data(spi_tx_data),
    .rx_data(spi_rx_data),
    .busy(spi_busy),
    .done(spi_done),
    .sclk(ACL_SCLK),
    .mosi(ACL_MOSI),
    .miso(ACL_MISO)
);

// Accelerometer controller
adxl362_controller sensor_inst (
    .clk(CLK100MHZ),
    .reset(reset),
    .spi_start(spi_start),
    .spi_tx_data(spi_tx_data),
    .spi_rx_data(spi_rx_data),
    .spi_busy(spi_busy),
    .spi_done(spi_done),
    .acl_csn(ACL_CSN),
    .device_id(device_id),
    .id_valid(id_valid),
    .x_data(x_data),
    .y_data(y_data),
    .z_data(z_data),
    .data_valid(data_valid)
);

// X-axis filter
moving_average filter_x (
    .clk(CLK100MHZ),
    .reset(reset),
    .data_in(x_data),
    .data_valid(data_valid),
    .data_out(x_filtered),
    .filter_valid(x_filter_valid)
);

// Y-axis filter
moving_average filter_y (
    .clk(CLK100MHZ),
    .reset(reset),
    .data_in(y_data),
    .data_valid(data_valid),
    .data_out(y_filtered),
    .filter_valid(y_filter_valid)
);

// Z-axis filter
moving_average filter_z (
    .clk(CLK100MHZ),
    .reset(reset),
    .data_in(z_data),
    .data_valid(data_valid),
    .data_out(z_filtered),
    .filter_valid(z_filter_valid)
);

assign diagnostic_valid = x_filter_valid &
                          y_filter_valid &
                          z_filter_valid;

// Motion detector
motion_detector #(
    .MOTION_THRESHOLD(100),
    .VIBRATION_THRESHOLD(300)
) motion_inst (
    .clk(CLK100MHZ),
    .reset(reset),
    .data_valid(diagnostic_valid),
    .x_raw(x_data),
    .y_raw(y_data),
    .z_raw(z_data),
    .x_filtered(x_filtered),
    .y_filtered(y_filtered),
    .z_filtered(z_filtered),
    .stationary(stationary),
    .motion_detected(motion_detected),
    .vibration_detected(vibration_detected),
    .activity_level(activity_level)
);

assign activity_display = (activity_level > 19'd4095)
                        ? 12'hFFF
                        : activity_level[11:0];

// I2C master
i2c_master #(
    .CLK_FREQ(100_000_000),
    .I2C_FREQ(100_000)
) i2c_inst (
    .clk(CLK100MHZ),
    .reset(reset),
    .start(i2c_start),
    .command(i2c_command),
    .tx_data(i2c_tx_data),
    .send_ack(i2c_send_ack),
    .rx_data(i2c_rx_data),
    .ack_received(i2c_ack_received),
    .busy(i2c_busy),
    .done(i2c_done),
    .scl(TMP_SCL),
    .sda(TMP_SDA)
);

// Temperature sensor controller
adt7420_controller temp_inst (
    .clk(CLK100MHZ),
    .reset(reset),
    .i2c_start(i2c_start),
    .i2c_command(i2c_command),
    .i2c_tx_data(i2c_tx_data),
    .i2c_send_ack(i2c_send_ack),
    .i2c_rx_data(i2c_rx_data),
    .i2c_ack_received(i2c_ack_received),
    .i2c_busy(i2c_busy),
    .i2c_done(i2c_done),
    .device_id(temp_device_id),
    .id_valid(temp_id_valid),
    .temperature_raw(temperature_raw),
    .temperature_valid(temperature_valid),
    .communication_error(communication_error)
);

// Packet timing and sequence counter
always @(posedge CLK100MHZ) begin

    if (reset) begin

        sequence_number <= 0;
        packet_sample_valid <= 0;
        temperature_ready <= 0;
        overflow_latched <= 0;

    end
    else begin

        // Allow motion diagnostics to update
        packet_sample_valid <= diagnostic_valid;

        // Track availability of temperature data
        if (temperature_valid)
            temperature_ready <= 1;

        // Increment sequence number for each packet attempt
        if (fifo_write_en)
            sequence_number <= sequence_number + 1'b1;

        // Preserve FIFO overflow status
        if (fifo_overflow)
            overflow_latched <= 1;

    end

end

// Diagnostic flags
assign diagnostic_flags = {
    overflow_latched,
    temperature_ready,
    communication_error,
    temp_id_valid,
    id_valid,
    vibration_detected,
    motion_detected,
    stationary
};

// Construct 128-bit sensor payload
assign fifo_data_in = {
    x_data,
    y_data,
    z_data,
    x_filtered,
    y_filtered,
    z_filtered,
    temperature_raw,
    diagnostic_flags,
    sequence_number
};

// Store one packet per valid filtered sample
assign fifo_write_en = packet_sample_valid;

// Sensor FIFO
sensor_fifo #(
    .DATA_WIDTH(128),
    .ADDR_WIDTH(4)
) fifo_inst (
    .clk(CLK100MHZ),
    .reset(reset),
    .write_en(fifo_write_en),
    .data_in(fifo_data_in),
    .read_en(fifo_read_en),
    .data_out(fifo_data_out),
    .read_valid(fifo_read_valid),
    .full(fifo_full),
    .empty(fifo_empty),
    .overflow(fifo_overflow),
    .underflow(fifo_underflow),
    .count(fifo_count)
);

// Packet formatter
packet_formatter packet_inst (
    .clk(CLK100MHZ),
    .reset(reset),
    .fifo_empty(fifo_empty),
    .fifo_data(fifo_data_out),
    .fifo_read_valid(fifo_read_valid),
    .fifo_read_en(fifo_read_en),
    .uart_busy(uart_busy),
    .uart_done(uart_done),
    .uart_start(uart_start),
    .uart_tx_data(uart_tx_data),
    .packet_busy(packet_busy),
    .packet_done(packet_done)
);

// UART transmitter
uart_tx #(
    .CLK_FREQ(100_000_000),
    .BAUD_RATE(115200)
) uart_inst (
    .clk(CLK100MHZ),
    .reset(reset),
    .start(uart_start),
    .tx_data(uart_tx_data),
    .busy(uart_busy),
    .done(uart_done),
    .tx(UART_RXD_OUT)
);

// LED display selection
always @(*) begin

    if (SW[4]) begin

        // Temperature mode
        if (SW[0])
            led_display = {
                temp_id_valid,
                communication_error,
                6'b0,
                temp_device_id
            };
        else
            led_display = {
                temp_id_valid,
                communication_error,
                temperature_raw[13:0]
            };

    end
    else if (SW[3]) begin

        // Motion diagnostic mode
        led_display = {
            id_valid,
            stationary,
            motion_detected,
            vibration_detected,
            activity_display
        };

    end
    else begin

        // Acceleration measurement mode
        case (SW[1:0])

            2'b00:
                led_display = SW[2] ? x_filtered : x_data;

            2'b01:
                led_display = SW[2] ? y_filtered : y_data;

            2'b10:
                led_display = SW[2] ? z_filtered : z_data;

            2'b11:
                led_display = {id_valid, 7'b0, device_id};

            default:
                led_display = 16'b0;

        endcase

    end

end

// Synchronize freeze switch
always @(posedge CLK100MHZ) begin
    if (reset) begin
        freeze_sync1 <= 0;
        freeze_sync2 <= 0;
    end
    else begin
        freeze_sync1 <= SW[5];
        freeze_sync2 <= freeze_sync1;
    end
end

// Capture and freeze LED measurements
always @(posedge CLK100MHZ) begin
    if (reset)
        frozen_display <= 16'b0;
    else if (!freeze_sync2)
        frozen_display <= led_display;
end

assign LED = frozen_display;

endmodule
