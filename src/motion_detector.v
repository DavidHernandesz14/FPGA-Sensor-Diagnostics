`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 04:50:39 PM
// Design Name: 
// Module Name: motion_detector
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


module motion_detector #(
    parameter MOTION_THRESHOLD = 100,
    parameter VIBRATION_THRESHOLD = 300
)(
    input wire clk,
    input wire reset,
    input wire data_valid,

    // Raw acceleration
    input wire signed [15:0] x_raw,
    input wire signed [15:0] y_raw,
    input wire signed [15:0] z_raw,

    // Filtered acceleration
    input wire signed [15:0] x_filtered,
    input wire signed [15:0] y_filtered,
    input wire signed [15:0] z_filtered,

    // Diagnostic outputs
    output reg stationary,
    output reg motion_detected,
    output reg vibration_detected,
    output reg [18:0] activity_level
);

// Signed differences
wire signed [16:0] x_diff;
wire signed [16:0] y_diff;
wire signed [16:0] z_diff;

// Absolute differences
wire [16:0] x_abs;
wire [16:0] y_abs;
wire [16:0] z_abs;

wire [18:0] total_activity;

// Calculate differences
assign x_diff = x_raw - x_filtered;
assign y_diff = y_raw - y_filtered;
assign z_diff = z_raw - z_filtered;

// Calculate absolute values
assign x_abs = x_diff[16] ? -x_diff : x_diff;
assign y_abs = y_diff[16] ? -y_diff : y_diff;
assign z_abs = z_diff[16] ? -z_diff : z_diff;

// Combine activity across all axes
assign total_activity = x_abs + y_abs + z_abs;

// Diagnostic logic
always @(posedge clk) begin

    if (reset) begin

        stationary         <= 0;
        motion_detected    <= 0;
        vibration_detected <= 0;
        activity_level     <= 0;

    end
    else if (data_valid) begin

        activity_level <= total_activity;

        if (total_activity >= VIBRATION_THRESHOLD) begin

            stationary         <= 0;
            motion_detected    <= 1;
            vibration_detected <= 1;

        end
        else if (total_activity >= MOTION_THRESHOLD) begin

            stationary         <= 0;
            motion_detected    <= 1;
            vibration_detected <= 0;

        end
        else begin

            stationary         <= 1;
            motion_detected    <= 0;
            vibration_detected <= 0;

        end

    end

end

endmodule