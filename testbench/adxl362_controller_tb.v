`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 03:46:58 PM
// Design Name: 
// Module Name: adxl362_controller_tb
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


module adxl362_controller_tb;

    reg clk = 0;
    reg reset = 1;
    reg miso = 0;

    wire spi_start;
    wire [7:0] spi_tx_data;
    wire [7:0] spi_rx_data;
    wire spi_busy;
    wire spi_done;

    wire acl_csn;
    wire sclk;
    wire mosi;

    wire [7:0] device_id;
    wire id_valid;

    integer errors = 0;
    integer i;
    integer clock_count = 0;

    reg [7:0] captured_cmd;
    reg [7:0] captured_addr;
    reg [7:0] captured_dummy;
    reg [7:0] sensor_id = 8'hAD;

    // Generate 100 MHz clock
    always #5 clk = ~clk;

    // Instantiate SPI master
    spi_master spi (
        .clk(clk),
        .reset(reset),
        .start(spi_start),
        .tx_data(spi_tx_data),
        .rx_data(spi_rx_data),
        .busy(spi_busy),
        .done(spi_done),
        .sclk(sclk),
        .mosi(mosi),
        .miso(miso)
    );

    // Instantiate accelerometer controller
    adxl362_controller dut (
        .clk(clk),
        .reset(reset),
        .spi_start(spi_start),
        .spi_tx_data(spi_tx_data),
        .spi_rx_data(spi_rx_data),
        .spi_busy(spi_busy),
        .spi_done(spi_done),
        .acl_csn(acl_csn),
        .device_id(device_id),
        .id_valid(id_valid)
    );

    // Count SPI clock pulses
    always @(posedge sclk) begin
        if (!acl_csn)
            clock_count = clock_count + 1;
        else begin
            $display("FAIL: Clock while sensor deselected");
            errors = errors + 1;
        end
    end

    // Simulated ADXL362 sensor
    initial begin

        captured_cmd = 0;
        captured_addr = 0;
        captured_dummy = 0;

        // Wait for chip selection
        @(negedge acl_csn);

        // Receive read command
        for (i = 7; i >= 0; i = i - 1) begin
            @(posedge sclk);
            captured_cmd[i] = mosi;
            @(negedge sclk);
        end

        // Receive register address
        for (i = 7; i >= 0; i = i - 1) begin
            @(posedge sclk);
            captured_addr[i] = mosi;
            @(negedge sclk);
        end

        // Return simulated manufacturer ID
        miso = sensor_id[7];

        for (i = 7; i >= 0; i = i - 1) begin
            @(posedge sclk);
            captured_dummy[i] = mosi;

            @(negedge sclk);
            if (i > 0)
                miso = sensor_id[i-1];
        end

        miso = 0;

    end

    // Automated verification
    initial begin

        repeat (5) @(negedge clk);
        reset = 0;

        // Wait for transaction to finish
        @(negedge acl_csn);
        @(posedge acl_csn);

        repeat (5) @(negedge clk);

        // Test 1: Read command
        if (captured_cmd === 8'h0B)
            $display("PASS: Read command = %h", captured_cmd);
        else begin
            $display("FAIL: Incorrect read command");
            errors = errors + 1;
        end

        // Test 2: Register address
        if (captured_addr === 8'h00)
            $display("PASS: Register address = %h", captured_addr);
        else begin
            $display("FAIL: Incorrect register address");
            errors = errors + 1;
        end

        // Test 3: Dummy byte
        if (captured_dummy === 8'h00)
            $display("PASS: Dummy byte = %h", captured_dummy);
        else begin
            $display("FAIL: Incorrect dummy byte");
            errors = errors + 1;
        end

        // Test 4: Manufacturer ID
        if (device_id === 8'hAD)
            $display("PASS: Device ID = %h", device_id);
        else begin
            $display("FAIL: Incorrect device ID");
            errors = errors + 1;
        end

        // Test 5: Identification status
        if (id_valid === 1'b1)
            $display("PASS: Device identification valid");
        else begin
            $display("FAIL: Device identification invalid");
            errors = errors + 1;
        end

        // Test 6: SPI clock count
        if (clock_count == 24)
            $display("PASS: 24 SPI clock pulses");
        else begin
            $display("FAIL: Clock count = %0d", clock_count);
            errors = errors + 1;
        end

        // Test 7: Chip deselected
        if (acl_csn === 1'b1)
            $display("PASS: Sensor deselected");
        else begin
            $display("FAIL: Chip select");
            errors = errors + 1;
        end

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
