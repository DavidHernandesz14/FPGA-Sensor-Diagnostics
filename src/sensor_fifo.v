`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 06:56:05 PM
// Design Name: 
// Module Name: sensor_fifo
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


module sensor_fifo #(
    parameter DATA_WIDTH = 128,
    parameter ADDR_WIDTH = 4
)(
    input wire clk,
    input wire reset,

    // Write interface
    input wire write_en,
    input wire [DATA_WIDTH-1:0] data_in,

    // Read interface
    input wire read_en,
    output reg [DATA_WIDTH-1:0] data_out,
    output reg read_valid,

    // Status flags
    output wire full,
    output wire empty,
    output reg overflow,
    output reg underflow,

    output reg [ADDR_WIDTH:0] count
);

localparam DEPTH = 2 ** ADDR_WIDTH;

// FIFO memory
reg [DATA_WIDTH-1:0] memory [0:DEPTH-1];

// Read and write pointers
reg [ADDR_WIDTH-1:0] write_ptr;
reg [ADDR_WIDTH-1:0] read_ptr;

// Status flags
assign full = (count == DEPTH);
assign empty = (count == 0);

// Valid operations
wire write_valid;
wire pop_valid;

assign pop_valid = read_en && !empty;
assign write_valid = write_en && (!full || pop_valid);

// Sequential logic
always @(posedge clk) begin

    if (reset) begin

        write_ptr  <= 0;
        read_ptr   <= 0;
        count      <= 0;
        data_out   <= 0;
        read_valid <= 0;
        overflow   <= 0;
        underflow  <= 0;

    end
    else begin

        read_valid <= 0;
        overflow   <= 0;
        underflow  <= 0;

        // Write data into FIFO
        if (write_valid) begin

            memory[write_ptr] <= data_in;
            write_ptr <= write_ptr + 1'b1;

        end

        // Read data from FIFO
        if (pop_valid) begin

            data_out <= memory[read_ptr];
            read_ptr <= read_ptr + 1'b1;
            read_valid <= 1;

        end

        // Update FIFO count
        case ({write_valid, pop_valid})

            2'b10: count <= count + 1'b1;

            2'b01: count <= count - 1'b1;

            default: count <= count;

        endcase

        // Error detection
        if (write_en && !write_valid)
            overflow <= 1;

        if (read_en && !pop_valid)
            underflow <= 1;

    end

end

endmodule
