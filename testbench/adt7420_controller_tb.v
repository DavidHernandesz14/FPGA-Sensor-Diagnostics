`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 06:32:43 PM
// Design Name: 
// Module Name: adt7420_controller_tb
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


module adt7420_controller_tb;

    reg clk;
    reg reset;

    wire i2c_start;
    wire [2:0] i2c_command;
    wire [7:0] i2c_tx_data;
    wire i2c_send_ack;

    wire [7:0] i2c_rx_data;
    wire i2c_ack_received;
    wire i2c_busy;
    wire i2c_done;

    wire [7:0] device_id;
    wire id_valid;

    wire signed [15:0] temperature_raw;
    wire temperature_valid;
    wire communication_error;

    // I2C bus with pull-up resistors
    tri1 scl;
    tri1 sda;

    reg slave_drive_low;

    integer errors;

    assign sda = slave_drive_low ? 1'b0 : 1'bz;

    // Generate 100 MHz clock
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Instantiate I2C master
    i2c_master master (
        .clk(clk),
        .reset(reset),
        .start(i2c_start),
        .command(i2c_command),
        .tx_data(i2c_tx_data),
        .send_ack(i2c_send_ack),
        .rx_data(i2c_rx_data),
        .ack_received(i2c_ack_received),
        .busy(i2c_busy),
        .done(i2c_done),
        .scl(scl),
        .sda(sda)
    );

    // Instantiate temperature controller
    adt7420_controller #(
        .STARTUP_DELAY(100),
        .SAMPLE_DELAY(100)
    ) dut (
        .clk(clk),
        .reset(reset),
        .i2c_start(i2c_start),
        .i2c_command(i2c_command),
        .i2c_tx_data(i2c_tx_data),
        .i2c_send_ack(i2c_send_ack),
        .i2c_rx_data(i2c_rx_data),
        .i2c_ack_received(i2c_ack_received),
        .i2c_busy(i2c_busy),
        .i2c_done(i2c_done),
        .device_id(device_id),
        .id_valid(id_valid),
        .temperature_raw(temperature_raw),
        .temperature_valid(temperature_valid),
        .communication_error(communication_error)
    );

    // Wait for START or repeated START
    task wait_start;
        begin : start_search
            forever begin
                @(negedge sda);
                if (scl === 1'b1)
                    disable start_search;
            end
        end
    endtask

    // Wait for STOP
    task wait_stop;
        begin : stop_search
            forever begin
                @(posedge sda);
                if (scl === 1'b1)
                    disable stop_search;
            end
        end
    endtask

    // Receive byte from master
    task receive_byte;
        input [7:0] expected;
        input acknowledge;

        integer i;
        reg [7:0] received;

        begin

            received = 0;

            if (scl === 1'b1)
                @(negedge scl);

            for (i = 7; i >= 0; i = i - 1) begin
                @(posedge scl);
                received[i] = sda;
                @(negedge scl);
            end

            if (received !== expected) begin
                $display("FAIL: Expected %h, received %h",
                         expected, received);
                errors = errors + 1;
            end

            // Send ACK or NACK
            slave_drive_low = acknowledge;

            @(posedge scl);
            @(negedge scl);

            slave_drive_low = 0;

        end
    endtask

    // Transmit byte to master
    task send_byte;
        input [7:0] data;
        input expected_ack;

        integer i;

        begin

            for (i = 7; i >= 0; i = i - 1) begin

                slave_drive_low = ~data[i];

                @(posedge scl);
                @(negedge scl);

            end

            slave_drive_low = 0;

            // Verify master's ACK or NACK
            @(posedge scl);

            if (sda !== ~expected_ack) begin
                $display("FAIL: Incorrect master ACK/NACK");
                errors = errors + 1;
            end

            @(negedge scl);

        end
    endtask

    // Simulate temperature measurement
    task send_temperature;
        input signed [15:0] temperature;

        begin

            wait_start;

            receive_byte(8'h96, 1);
            receive_byte(8'h00, 1);

            wait_start;

            receive_byte(8'h97, 1);

            send_byte(temperature[15:8], 1);
            send_byte(temperature[7:0], 0);

            wait_stop;

        end
    endtask

    // Verify temperature measurement
    task check_temperature;
        input signed [15:0] expected;

        begin

            @(posedge temperature_valid);
            @(negedge clk);

            if (temperature_raw === expected) begin

                $display("PASS: Raw=%0d Temperature=%0.2f C",
                    temperature_raw,
                    $itor(temperature_raw) / 128.0);

            end
            else begin

                $display("FAIL: Expected %0d, received %0d",
                         expected, temperature_raw);

                errors = errors + 1;

            end

        end
    endtask

    // Main test sequence
    initial begin

        $display("START: adt7420_controller_tb");

        errors = 0;
        reset = 1;
        slave_drive_low = 0;

        #50;
        reset = 0;

        // Test 1: Sensor identification
        wait_start;

        receive_byte(8'h96, 1);
        receive_byte(8'h0B, 1);

        wait_start;

        receive_byte(8'h97, 1);
        send_byte(8'hCB, 0);

        wait_stop;

        wait(id_valid === 1'b1);

        if (device_id === 8'hCB)
            $display("PASS: Device identification");
        else begin
            $display("FAIL: Device identification");
            errors = errors + 1;
        end

        // Test 2: Configure 16-bit resolution
        wait_start;

        receive_byte(8'h96, 1);
        receive_byte(8'h03, 1);
        receive_byte(8'h80, 1);

        wait_stop;

        $display("Configuration transaction complete");

        // Test 3: Room temperature (25 C)
        send_temperature(3200);
        check_temperature(3200);

        // Test 4: Warm temperature (40 C)
        send_temperature(5120);
        check_temperature(5120);

        // Test 5: Cold temperature (-10 C)
        send_temperature(-1280);
        check_temperature(-1280);

        // Test 6: Zero temperature
        send_temperature(0);
        check_temperature(0);

        // Test 7: Fractional temperature (23.5 C)
        send_temperature(3008);
        check_temperature(3008);

        // Test 8: Communication status
        if (communication_error === 1'b0)
            $display("PASS: No communication errors");
        else begin
            $display("FAIL: Communication error");
            errors = errors + 1;
        end

        // Test 9: Sensor fails to acknowledge
        wait_start;

        receive_byte(8'h96, 0);

        wait_stop;

        #100;

        if (communication_error === 1'b1)
            $display("PASS: NACK error detected");
        else begin
            $display("FAIL: NACK error not detected");
            errors = errors + 1;
        end

        // Test 10: Reset verification
        reset = 1;

        #50;

        if (communication_error === 1'b0 &&
            id_valid === 1'b0 &&
            temperature_raw === 16'd0)
            $display("PASS: Reset");
        else begin
            $display("FAIL: Reset");
            errors = errors + 1;
        end

        $display("--------------------------------");
        $display("Test complete: %0d errors", errors);
        $display("--------------------------------");

        $finish;

    end

    // Simulation timeout: 10 ms
    initial begin
        #10000000;
        $display("FAIL: Simulation timeout");
        $finish;
    end

endmodule