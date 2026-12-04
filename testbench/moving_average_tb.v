`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 04:38:16 PM
// Design Name: 
// Module Name: moving_average_tb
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


module moving_average_tb;

    reg clk = 0;
    reg reset = 1;

    reg signed [15:0] data_in = 0;
    reg data_valid = 0;

    wire signed [15:0] data_out;
    wire filter_valid;

    integer errors = 0;
    integer i;

    // Generate 100 MHz clock
    always #5 clk = ~clk;

    // Instantiate moving-average filter
    moving_average dut (
        .clk(clk),
        .reset(reset),
        .data_in(data_in),
        .data_valid(data_valid),
        .data_out(data_out),
        .filter_valid(filter_valid)
    );

    // Send a measurement
    task send_sample;
        input signed [15:0] sample;
        begin
            @(negedge clk);
            data_in = sample;
            data_valid = 1;

            @(negedge clk);
            data_valid = 0;
        end
    endtask

    // Verify filtered output
    task check_output;
        input signed [15:0] expected;
        begin
            if (data_out === expected &&
                filter_valid === 1'b1) begin

                $display("PASS: Average = %0d", data_out);

            end
            else begin

                $display("FAIL: Expected %0d, received %0d",
                         expected, data_out);
                errors = errors + 1;

            end
        end
    endtask

    // Reset filter
    task reset_filter;
        begin
            @(negedge clk);
            reset = 1;
            data_valid = 0;

            repeat (2) @(negedge clk);
            reset = 0;
        end
    endtask

    initial begin

        reset_filter;

        // Test 1: Buffer initialization
        for (i = 0; i < 7; i = i + 1)
            send_sample(1000);

        if (filter_valid === 1'b0)
            $display("PASS: Buffer initialization");
        else
            errors = errors + 1;

        // Test 2: Constant acceleration
        send_sample(1000);
        check_output(1000);

        // Test 3: Sudden acceleration change
        send_sample(1800);
        check_output(1100);

        send_sample(1800);
        check_output(1200);

        send_sample(1800);
        check_output(1300);

        // Test 4: Complete transition
        repeat (5)
            send_sample(1800);

        check_output(1800);

        // Test 5: Negative acceleration
        reset_filter;

        repeat (8)
            send_sample(-1000);

        check_output(-1000);

        // Test 6: Mixed signed measurements
        reset_filter;

        repeat (4)
            send_sample(1000);

        repeat (4)
            send_sample(-1000);

        check_output(0);

        // Test 7: Noise filtering
        reset_filter;

        send_sample(980);
        send_sample(1020);
        send_sample(990);
        send_sample(1010);
        send_sample(975);
        send_sample(1025);
        send_sample(995);
        send_sample(1005);

        check_output(1000);

        // Test 8: Maximum signed value
        reset_filter;

        repeat (8)
            send_sample(32767);

        check_output(32767);

        // Test 9: Minimum signed value
        reset_filter;

        repeat (8)
            send_sample(-32768);

        check_output(-32768);

        // Test 10: Reset verification
        reset_filter;

        if (data_out === 16'd0 &&
            filter_valid === 1'b0)
            $display("PASS: Reset");
        else
            errors = errors + 1;

        $display("--------------------------------");
        $display("Test complete: %0d errors", errors);
        $display("--------------------------------");

        $finish;

    end

    // Simulation timeout
    initial begin
        #100000;
        $display("FAIL: Simulation timeout");
        $finish;
    end

endmodule
