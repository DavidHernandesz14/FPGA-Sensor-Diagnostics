`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 04:32:52 PM
// Design Name: 
// Module Name: moving_average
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


module moving_average (
    input wire clk,
    input wire reset,

    // Incoming sensor measurement
    input wire signed [15:0] data_in,
    input wire data_valid,

    // Filtered measurement
    output reg signed [15:0] data_out,
    output reg filter_valid
);

// Filter parameters
localparam WINDOW_SIZE = 8;
localparam SHIFT_BITS = 3;

// Circular buffer
reg signed [15:0] buffer [0:WINDOW_SIZE-1];

// Internal registers
reg [2:0] write_ptr;
reg [3:0] sample_count;
reg signed [18:0] sum;

wire signed [18:0] new_sum;

integer i;

// Running-sum calculation
assign new_sum = sum - buffer[write_ptr] + data_in;

// Sequential logic
always @(posedge clk) begin

    if (reset) begin

        write_ptr    <= 0;
        sample_count <= 0;
        sum          <= 0;
        data_out     <= 0;
        filter_valid <= 0;

        for (i = 0; i < WINDOW_SIZE; i = i + 1)
            buffer[i] <= 0;

    end
    else begin

        filter_valid <= 0;

        if (data_valid) begin

            // Replace oldest measurement
            buffer[write_ptr] <= data_in;

            // Update running sum
            sum <= new_sum;

            // Advance circular buffer
            write_ptr <= write_ptr + 1'b1;

            // Count initial samples
            if (sample_count < WINDOW_SIZE)
                sample_count <= sample_count + 1'b1;

            // Produce output when buffer is full
            if (sample_count >= WINDOW_SIZE - 1) begin

                data_out <= new_sum >>> SHIFT_BITS;
                filter_valid <= 1;

            end

        end

    end

end

endmodule
