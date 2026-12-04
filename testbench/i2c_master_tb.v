`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 06:26:17 PM
// Design Name: 
// Module Name: i2c_master_tb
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


module i2c_master_tb;

    reg clk;
    reg reset;
    reg start;

    reg [2:0] command;
    reg [7:0] tx_data;
    reg send_ack;

    wire [7:0] rx_data;
    wire ack_received;
    wire busy;
    wire done;

    // I2C bus with pull-up resistors
    tri1 scl;
    tri1 sda;

    reg slave_drive_low;

    integer errors;
    integer i;

    reg [7:0] captured_data;
    reg [7:0] slave_data;

    localparam CMD_START = 3'd0;
    localparam CMD_STOP  = 3'd1;
    localparam CMD_WRITE = 3'd2;
    localparam CMD_READ  = 3'd3;

    assign sda = slave_drive_low ? 1'b0 : 1'bz;

    // Generate 100 MHz clock
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Instantiate I2C master
    i2c_master dut (
        .clk(clk),
        .reset(reset),
        .start(start),
        .command(command),
        .tx_data(tx_data),
        .send_ack(send_ack),
        .rx_data(rx_data),
        .ack_received(ack_received),
        .busy(busy),
        .done(done),
        .scl(scl),
        .sda(sda)
    );

    // Execute an I2C command
    task execute_command;
        input [2:0] cmd;
        input [7:0] data;
        input ack;

        begin

            @(negedge clk);

            command = cmd;
            tx_data = data;
            send_ack = ack;
            start = 1;

            @(negedge clk);
            start = 0;

            wait(done == 1'b1);

            @(negedge clk);

        end
    endtask

    initial begin

        errors = 0;

        reset = 1;
        start = 0;
        command = 0;
        tx_data = 0;
        send_ack = 0;
        slave_drive_low = 0;

        captured_data = 0;
        slave_data = 8'hA5;

        #50;
        reset = 0;

        // Test 1: Idle bus
        #100;

        if (scl === 1'b1 && sda === 1'b1)
            $display("PASS: Idle bus");
        else begin
            $display("FAIL: Idle bus");
            errors = errors + 1;
        end

        // Test 2: START condition
        execute_command(CMD_START, 0, 0);

        if (scl === 1'b0 && sda === 1'b0)
            $display("PASS: START condition");
        else begin
            $display("FAIL: START condition");
            errors = errors + 1;
        end

        // Test 3: Write byte with ACK
        fork

            begin
                execute_command(CMD_WRITE, 8'h96, 0);
            end

            begin

                for (i = 7; i >= 0; i = i - 1) begin

                    @(posedge scl);
                    captured_data[i] = sda;

                    @(negedge scl);

                end

                // Slave acknowledges byte
                slave_drive_low = 1;

                @(posedge scl);
                @(negedge scl);

                slave_drive_low = 0;

            end

        join

        if (captured_data === 8'h96)
            $display("PASS: Transmitted byte = %h",
                     captured_data);
        else begin
            $display("FAIL: Transmitted byte");
            errors = errors + 1;
        end

        if (ack_received === 1'b1)
            $display("PASS: ACK received");
        else begin
            $display("FAIL: ACK received");
            errors = errors + 1;
        end

        // Test 4: Write byte with NACK
        execute_command(CMD_WRITE, 8'h55, 0);

        if (ack_received === 1'b0)
            $display("PASS: NACK received");
        else begin
            $display("FAIL: NACK received");
            errors = errors + 1;
        end

        // Test 5: Repeated START
        execute_command(CMD_START, 0, 0);

        if (scl === 1'b0 && sda === 1'b0)
            $display("PASS: Repeated START");
        else begin
            $display("FAIL: Repeated START");
            errors = errors + 1;
        end

        // Test 6: Read byte and send ACK
        fork

            begin
                execute_command(CMD_READ, 0, 1);
            end

            begin

                for (i = 7; i >= 0; i = i - 1) begin

                    slave_drive_low = ~slave_data[i];

                    @(posedge scl);
                    @(negedge scl);

                end

                slave_drive_low = 0;

                // Verify master ACK
                @(posedge scl);

                if (sda === 1'b0)
                    $display("PASS: Master sends ACK");
                else begin
                    $display("FAIL: Master ACK");
                    errors = errors + 1;
                end

                @(negedge scl);

            end

        join

        if (rx_data === 8'hA5)
            $display("PASS: Received byte = %h", rx_data);
        else begin
            $display("FAIL: Received byte = %h", rx_data);
            errors = errors + 1;
        end

        // Test 7: Read byte and send NACK
        slave_data = 8'h3C;

        fork

            begin
                execute_command(CMD_READ, 0, 0);
            end

            begin

                for (i = 7; i >= 0; i = i - 1) begin

                    slave_drive_low = ~slave_data[i];

                    @(posedge scl);
                    @(negedge scl);

                end

                slave_drive_low = 0;

                // Verify master NACK
                @(posedge scl);

                if (sda === 1'b1)
                    $display("PASS: Master sends NACK");
                else begin
                    $display("FAIL: Master NACK");
                    errors = errors + 1;
                end

                @(negedge scl);

            end

        join

        if (rx_data === 8'h3C)
            $display("PASS: Received byte = %h", rx_data);
        else begin
            $display("FAIL: Received byte = %h", rx_data);
            errors = errors + 1;
        end

        // Test 8: STOP condition
        execute_command(CMD_STOP, 0, 0);

        if (scl === 1'b1 && sda === 1'b1)
            $display("PASS: STOP condition");
        else begin
            $display("FAIL: STOP condition");
            errors = errors + 1;
        end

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
