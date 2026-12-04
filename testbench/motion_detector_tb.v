`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 04:53:59 PM
// Design Name: 
// Module Name: motion_detector_tb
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


module motion_detector_tb;

    reg clk;
    reg reset, data_valid;

    reg signed [15:0] x_raw, y_raw, z_raw;
    reg signed [15:0] x_filtered, y_filtered, z_filtered;

    wire stationary;
    wire motion_detected;
    wire vibration_detected;
    wire [18:0] activity_level;

    integer errors;

    // Generate 100 MHz clock
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Instantiate motion detector
    motion_detector dut (
        .clk(clk),
        .reset(reset),
        .data_valid(data_valid),
        .x_raw(x_raw),
        .y_raw(y_raw),
        .z_raw(z_raw),
        .x_filtered(x_filtered),
        .y_filtered(y_filtered),
        .z_filtered(z_filtered),
        .stationary(stationary),
        .motion_detected(motion_detected),
        .vibration_detected(vibration_detected),
        .activity_level(activity_level)
    );

    // Test individual activity levels
    task test_activity;

        input signed [15:0] x, y, z;
        input [18:0] expected_activity;
        input expected_s, expected_m, expected_v;

        begin

            #2;

            x_raw = x;
            y_raw = y;
            z_raw = z;

            data_valid = 1;

            #10;

            data_valid = 0;

            if (activity_level !== expected_activity ||
                {stationary, motion_detected, vibration_detected} !==
                {expected_s, expected_m, expected_v}) begin

                errors = errors + 1;

                $display("FAIL: activity=%0d expected=%0d flags=%b expected=%b",
                    activity_level, expected_activity,
                    {stationary, motion_detected, vibration_detected},
                    {expected_s, expected_m, expected_v});

            end
            else begin

                $display("PASS: Activity=%0d S=%b M=%b V=%b",
                    activity_level, stationary,
                    motion_detected, vibration_detected);

            end

            #8;

        end

    endtask

    // Main test sequence
    initial begin

        $display("START: motion_detector_tb");

        errors = 0;
        reset = 1;
        data_valid = 0;

        x_raw = 0;
        y_raw = 0;
        z_raw = 0;

        x_filtered = 0;
        y_filtered = 0;
        z_filtered = 0;

        #20;
        reset = 0;

        // Test 1: Stationary
        test_activity(0, 0, 0, 0, 1, 0, 0);

        // Test 2: Minor sensor noise
        test_activity(20, -15, 10, 45, 1, 0, 0);

        // Test 3: Below motion threshold
        test_activity(99, 0, 0, 99, 1, 0, 0);

        // Test 4: Exact motion threshold
        test_activity(100, 0, 0, 100, 0, 1, 0);

        // Test 5: Moderate motion
        test_activity(100, -50, 75, 225, 0, 1, 0);

        // Test 6: Below vibration threshold
        test_activity(100, 100, 99, 299, 0, 1, 0);

        // Test 7: Exact vibration threshold
        test_activity(100, 100, 100, 300, 0, 1, 1);

        // Test 8: High activity
        test_activity(500, -400, 300, 1200, 0, 1, 1);

        // Test 9: Negative acceleration
        test_activity(-100, -100, -100, 300, 0, 1, 1);

        // Test 10: Return to stationary
        test_activity(5, -5, 5, 15, 1, 0, 0);

        // Test 11: Maximum possible differences
        x_filtered = -32768;
        y_filtered = -32768;
        z_filtered = -32768;

        test_activity(32767, 32767, 32767,
                      196605, 0, 1, 1);

        // Test 12: Reset verification
        reset = 1;

        #20;

        if (activity_level !== 19'd0 ||
            {stationary, motion_detected, vibration_detected}
            !== 3'b000) begin

            errors = errors + 1;
            $display("FAIL: Reset");

        end
        else begin

            $display("PASS: Reset");

        end

        $display("--------------------------------");
        $display("Test complete: %0d errors", errors);
        $display("--------------------------------");

        $finish;

    end

endmodule