`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 03:20:40 PM
// Design Name: 
// Module Name: spi_master_tb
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


module spi_master_tb;

    // Input signals
    reg clk;
    reg reset;
    reg start;
    reg [7:0] tx_data;
    reg miso;

    // Output signals
    wire [7:0] rx_data;
    wire busy;
    wire done;
    wire sclk;
    wire mosi;

    // Verification variables
    integer errors = 0;
    reg [7:0] captured_tx;
    reg [7:0] sensor_data;
    
    // Device Under Test
spi_master #(
    .CLK_FREQ(100_000_000),
    .SPI_FREQ(1_000_000)
) dut (
    .clk(clk),
    .reset(reset),
    .start(start),
    .tx_data(tx_data),
    .rx_data(rx_data),
    .busy(busy),
    .done(done),
    .sclk(sclk),
    .mosi(mosi),
    .miso(miso)
);

// Generate 100 MHz system clock
initial clk = 0;
always #5 clk = ~clk;

// Reusable SPI transfer test
task test_transfer;
    input [7:0] send_byte;
    input [7:0] receive_byte;

    integer i;

    begin
        captured_tx = 0;
        sensor_data = receive_byte;

        @(negedge clk);
        tx_data = send_byte;
        miso = sensor_data[7];
        start = 1;

        @(negedge clk);
        start = 0;

        for (i = 7; i >= 0; i = i - 1) begin
            @(posedge sclk);
            captured_tx[i] = mosi;

            @(negedge sclk);
            if (i > 0)
                miso = sensor_data[i-1];
        end

        wait (done == 1);

        if (captured_tx !== send_byte) begin
            $display("FAIL: MOSI transmission");
            errors = errors + 1;
        end
        else
            $display("PASS: MOSI = %h", captured_tx);

        if (rx_data !== receive_byte) begin
            $display("FAIL: MISO reception");
            errors = errors + 1;
        end
        else
            $display("PASS: MISO = %h", rx_data);

    end
endtask

initial begin
    // Initialize inputs
    reset = 1;
    start = 0;
    tx_data = 0;
    miso = 0;

    // Reset the SPI controller
    repeat (5) @(negedge clk);
    reset = 0;

    // Test 1: Full-duplex communication
    $display("TEST 1: Full-duplex communication");
    test_transfer(8'hB2, 8'hAD);

    // Test 2: All ones transmitted
    $display("TEST 2: All ones transmitted");
    test_transfer(8'hFF, 8'h00);

    // Test 3: Alternating bits
    $display("TEST 3: Alternating bits");
    test_transfer(8'h55, 8'hAA);

    // Test 4: All zeros transmitted
    $display("TEST 4: All zeros transmitted");
    test_transfer(8'h00, 8'hFF);

    // Test 5: Arbitrary data
    $display("TEST 5: Arbitrary data");
    test_transfer(8'h96, 8'h37);

    // Final results
    $display("----------------------------");
    $display("Test complete: %0d errors", errors);
    $display("----------------------------");

    $finish;
end

// Simulation timeout
initial begin
    #100000;
    $display("FAIL: Simulation timeout");
    $finish;
end

endmodule

