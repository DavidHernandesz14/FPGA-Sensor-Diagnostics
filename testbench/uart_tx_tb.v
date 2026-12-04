`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 07:15:04 PM
// Design Name: 
// Module Name: uart_tx_tb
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


module uart_tx_tb;

    reg clk;
    reg reset;
    reg start;
    reg [7:0] tx_data;

    wire busy;
    wire done;
    wire tx;

    integer errors;

    localparam BIT_PERIOD = 8680;

    // Generate 100 MHz clock
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Instantiate UART transmitter
    uart_tx #(
        .CLK_FREQ(100_000_000),
        .BAUD_RATE(115200)
    ) dut (
        .clk(clk),
        .reset(reset),
        .start(start),
        .tx_data(tx_data),
        .busy(busy),
        .done(done),
        .tx(tx)
    );

    // Transmit and verify one byte
    task test_byte;

        input [7:0] value;

        reg [7:0] received;
        integer i;

        begin

            #2;
            tx_data = value;
            start = 1;

            #10;
            start = 0;

            // Sample middle of start bit
            #(BIT_PERIOD / 2);

            if (tx !== 1'b0 || busy !== 1'b1) begin
                $display("FAIL: Start bit or busy");
                errors = errors + 1;
            end

            // Receive eight data bits
            for (i = 0; i < 8; i = i + 1) begin

                #BIT_PERIOD;
                received[i] = tx;

            end

            // Verify stop bit
            #BIT_PERIOD;

            if (tx !== 1'b1) begin
                $display("FAIL: Stop bit");
                errors = errors + 1;
            end

            // Compare transmitted and received data
            if (received === value)
                $display("PASS: TX=%h RX=%h",
                         value, received);
            else begin
                $display("FAIL: TX=%h RX=%h",
                         value, received);
                errors = errors + 1;
            end

            // Wait for transmission completion
            wait(done === 1'b1);

            #20;

            if (busy !== 1'b0 || tx !== 1'b1) begin
                $display("FAIL: Return to idle");
                errors = errors + 1;
            end

        end

    endtask

    // Main test sequence
    initial begin

        $display("START: uart_tx_tb");

        errors = 0;
        reset = 1;
        start = 0;
        tx_data = 0;

        #50;
        reset = 0;

        #20;

        // Test 1: Idle condition
        if (tx === 1'b1 && busy === 1'b0)
            $display("PASS: Idle condition");
        else begin
            $display("FAIL: Idle condition");
            errors = errors + 1;
        end

        // Test 2: All zeros
        test_byte(8'h00);

        // Test 3: All ones
        test_byte(8'hFF);

        // Test 4: Alternating bits
        test_byte(8'h55);

        // Test 5: Inverse alternating bits
        test_byte(8'hAA);

        // Test 6: Mixed data
        test_byte(8'h96);

        // Test 7: ASCII character A
        test_byte(8'h41);

        // Test 8: ASCII character Z
        test_byte(8'h5A);

        // Test 9: Reset during transmission
        #2;
        tx_data = 8'hA5;
        start = 1;

        #10;
        start = 0;

        #20000;
        reset = 1;

        #20;

        if (tx === 1'b1 &&
            busy === 1'b0 &&
            done === 1'b0)
            $display("PASS: Reset during transmission");
        else begin
            $display("FAIL: Reset during transmission");
            errors = errors + 1;
        end

        reset = 0;

        // Test 10: Transmission after reset
        test_byte(8'hCB);

        $display("--------------------------------");
        $display("Test complete: %0d errors", errors);
        $display("--------------------------------");

        $finish;

    end

    // Simulation timeout
    initial begin
        #2000000;
        $display("FAIL: Simulation timeout");
        $finish;
    end

endmodule