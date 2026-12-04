`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 04:05:06 PM
// Design Name: 
// Module Name: adxl362_accel_tb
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


module adxl362_accel_tb;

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

    wire signed [15:0] x_data;
    wire signed [15:0] y_data;
    wire signed [15:0] z_data;
    wire data_valid;

    integer errors = 0;

    reg [7:0] captured_byte;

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
        .id_valid(id_valid),
        .x_data(x_data),
        .y_data(y_data),
        .z_data(z_data),
        .data_valid(data_valid)
    );

    // Reduce delays for faster simulation
    defparam dut.STARTUP_DELAY = 100;
    defparam dut.SAMPLE_DELAY = 100;

    // Simulate one SPI byte exchange
    task exchange_byte;
        input [7:0] response;
        input [7:0] expected_tx;

        integer i;
        reg [7:0] received;

        begin
            received = 0;

            for (i = 7; i >= 0; i = i - 1) begin

                miso = response[i];

                @(posedge sclk);
                received[i] = mosi;

                @(negedge sclk);

            end

            if (received !== expected_tx) begin
                $display("FAIL: Expected TX %h, got %h",
                         expected_tx, received);
                errors = errors + 1;
            end
        end
    endtask

    // Simulated accelerometer measurements
    task send_acceleration;
        input signed [15:0] x;
        input signed [15:0] y;
        input signed [15:0] z;

        begin
            @(negedge acl_csn);

            exchange_byte(8'h00, 8'h0B);
            exchange_byte(8'h00, 8'h0E);

            exchange_byte(x[7:0],  8'h00);
            exchange_byte(x[15:8], 8'h00);

            exchange_byte(y[7:0],  8'h00);
            exchange_byte(y[15:8], 8'h00);

            exchange_byte(z[7:0],  8'h00);
            exchange_byte(z[15:8], 8'h00);

            @(posedge acl_csn);
        end
    endtask

    // Verify reconstructed acceleration
    task check_acceleration;
        input signed [15:0] expected_x;
        input signed [15:0] expected_y;
        input signed [15:0] expected_z;

        begin
            @(posedge data_valid);
            @(negedge clk);

            if (x_data === expected_x &&
                y_data === expected_y &&
                z_data === expected_z) begin

                $display("PASS: X=%0d Y=%0d Z=%0d",
                         x_data, y_data, z_data);

            end
            else begin

                $display("FAIL: Expected X=%0d Y=%0d Z=%0d",
                         expected_x, expected_y, expected_z);

                $display("Received X=%0d Y=%0d Z=%0d",
                         x_data, y_data, z_data);

                errors = errors + 1;

            end
        end
    endtask

    // Main test sequence
    initial begin

        repeat (5) @(negedge clk);
        reset = 0;

        // Test 1: Sensor identification
        @(negedge acl_csn);

        exchange_byte(8'h00, 8'h0B);
        exchange_byte(8'h00, 8'h00);
        exchange_byte(8'hAD, 8'h00);

        @(posedge acl_csn);

        // Test 2: Sensor configuration
        @(negedge acl_csn);

        if (device_id === 8'hAD &&
            id_valid === 1'b1)
            $display("PASS: Sensor identification");
        else begin
            $display("FAIL: Sensor identification");
            errors = errors + 1;
        end

        exchange_byte(8'h00, 8'h0A);
        exchange_byte(8'h00, 8'h2D);
        exchange_byte(8'h00, 8'h02);

        @(posedge acl_csn);

        $display("Configuration transaction complete");

        // Test 3: Stationary board
        send_acceleration(0, 0, 1000);
        check_acceleration(0, 0, 1000);

        // Test 4: Positive acceleration
        send_acceleration(500, 250, 750);
        check_acceleration(500, 250, 750);

        // Test 5: Negative acceleration
        send_acceleration(-500, -250, -1000);
        check_acceleration(-500, -250, -1000);

        // Test 6: Mixed acceleration
        send_acceleration(1000, -500, 250);
        check_acceleration(1000, -500, 250);

        // Test 7: Zero acceleration
        send_acceleration(0, 0, 0);
        check_acceleration(0, 0, 0);

        // Test 8: Nominal measurement limits
        send_acceleration(2000, -2000, 0);
        check_acceleration(2000, -2000, 0);

        $display("--------------------------------");
        $display("Test complete: %0d errors", errors);
        $display("--------------------------------");

        $finish;

    end

    // Simulation timeout
    initial begin
        #1000000;
        $display("FAIL: Simulation timeout");
        $finish;
    end

endmodule
