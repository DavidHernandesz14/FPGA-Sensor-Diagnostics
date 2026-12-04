`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 07:22:44 PM
// Design Name: 
// Module Name: packet_formatter_tb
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


module packet_formatter_tb;

    reg clk;
    reg reset;

    // FIFO signals
    reg write_en;
    reg [127:0] data_in;

    wire [127:0] fifo_data;
    wire fifo_read_valid;
    wire fifo_read_en;

    wire fifo_full;
    wire fifo_empty;
    wire fifo_overflow;
    wire fifo_underflow;
    wire [4:0] fifo_count;

    // UART signals
    wire uart_start;
    wire [7:0] uart_tx_data;
    wire uart_busy;
    wire uart_done;
    wire tx;

    // Packet status
    wire packet_busy;
    wire packet_done;

    integer errors;
    integer i;
    integer packets_completed;

    reg [7:0] received_bytes [0:19];

    localparam BIT_PERIOD = 8680;

    // Generate 100 MHz clock
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Instantiate FIFO
    sensor_fifo #(
        .DATA_WIDTH(128),
        .ADDR_WIDTH(4)
    ) fifo_inst (
        .clk(clk),
        .reset(reset),
        .write_en(write_en),
        .data_in(data_in),
        .read_en(fifo_read_en),
        .data_out(fifo_data),
        .read_valid(fifo_read_valid),
        .full(fifo_full),
        .empty(fifo_empty),
        .overflow(fifo_overflow),
        .underflow(fifo_underflow),
        .count(fifo_count)
    );

    // Instantiate packet formatter
    packet_formatter dut (
        .clk(clk),
        .reset(reset),
        .fifo_empty(fifo_empty),
        .fifo_data(fifo_data),
        .fifo_read_valid(fifo_read_valid),
        .fifo_read_en(fifo_read_en),
        .uart_busy(uart_busy),
        .uart_done(uart_done),
        .uart_start(uart_start),
        .uart_tx_data(uart_tx_data),
        .packet_busy(packet_busy),
        .packet_done(packet_done)
    );

    // Instantiate UART transmitter
    uart_tx #(
        .CLK_FREQ(100_000_000),
        .BAUD_RATE(115200)
    ) uart_inst (
        .clk(clk),
        .reset(reset),
        .start(uart_start),
        .tx_data(uart_tx_data),
        .busy(uart_busy),
        .done(uart_done),
        .tx(tx)
    );

    // Count completed packets
    always @(posedge clk) begin
        if (reset)
            packets_completed <= 0;
        else if (packet_done)
            packets_completed <= packets_completed + 1;
    end

    // Write packet into FIFO
    task push_packet;
        input [127:0] payload;

        begin
            @(negedge clk);

            data_in = payload;
            write_en = 1;

            @(negedge clk);

            write_en = 0;
        end
    endtask

    // Receive one serialized UART byte
    task receive_uart_byte;
        output [7:0] received;

        integer bit_number;

        begin

            // Detect UART start bit
            @(negedge tx);

            #(BIT_PERIOD / 2);

            if (tx !== 1'b0) begin
                $display("FAIL: UART start bit");
                errors = errors + 1;
            end

            // Receive eight data bits
            for (bit_number = 0;
                 bit_number < 8;
                 bit_number = bit_number + 1) begin

                #BIT_PERIOD;
                received[bit_number] = tx;

            end

            // Verify stop bit
            #BIT_PERIOD;

            if (tx !== 1'b1) begin
                $display("FAIL: UART stop bit");
                errors = errors + 1;
            end

        end
    endtask

    // Receive and verify complete packet
    task verify_packet;

        input [127:0] expected_payload;
        input [15:0] expected_crc;

        reg [127:0] received_payload;
        reg [15:0] received_crc;

        integer j;

        begin

            received_payload = 0;

            // Receive all 20 bytes
            for (j = 0; j < 20; j = j + 1) begin

                receive_uart_byte(received_bytes[j]);

                $display("Byte %0d = %h",
                         j, received_bytes[j]);

            end

            // Verify packet header
            if (received_bytes[0] === 8'hAA &&
                received_bytes[1] === 8'h55)

                $display("PASS: Packet header");

            else begin

                $display("FAIL: Packet header");
                errors = errors + 1;

            end

            // Reconstruct 128-bit payload
            for (j = 2; j < 18; j = j + 1) begin

                received_payload = {
                    received_payload[119:0],
                    received_bytes[j]
                };

            end

            // Verify payload
            if (received_payload === expected_payload)

                $display("PASS: Packet payload");

            else begin

                $display("FAIL: Packet payload");
                $display("Expected: %h", expected_payload);
                $display("Received: %h", received_payload);

                errors = errors + 1;

            end

            // Reconstruct CRC
            received_crc = {
                received_bytes[18],
                received_bytes[19]
            };

            // Verify CRC
            if (received_crc === expected_crc)

                $display("PASS: CRC = %h", received_crc);

            else begin

                $display("FAIL: CRC");
                $display("Expected: %h", expected_crc);
                $display("Received: %h", received_crc);

                errors = errors + 1;

            end

        end
    endtask

    // Main test sequence
    initial begin

        $display("START: packet_formatter_tb");

        errors = 0;
        reset = 1;
        write_en = 0;
        data_in = 0;

        #50;
        reset = 0;

        #20;

        // Test 1: Idle condition
        if (fifo_empty === 1'b1 &&
            packet_busy === 1'b0 &&
            tx === 1'b1)

            $display("PASS: Idle condition");

        else begin

            $display("FAIL: Idle condition");
            errors = errors + 1;

        end

        // Load and receive two packets
        fork

            begin

                push_packet(
                    128'h000102030405060708090A0B0C0D0E0F
                );

                push_packet(
                    128'h123456789ABCDEF00123456789ABCDEF
                );

            end

            begin

                // Test 2: First packet
                $display("Testing packet 1");

                verify_packet(
                    128'h000102030405060708090A0B0C0D0E0F,
                    16'h3B37
                );

                // Test 3: Second packet
                $display("Testing packet 2");

                verify_packet(
                    128'h123456789ABCDEF00123456789ABCDEF,
                    16'h4EDB
                );

            end

        join

        // Wait for final transmission to finish
        #20000;

        // Test 4: Packet completion
        if (packets_completed === 2)

            $display("PASS: Two packets completed");

        else begin

            $display("FAIL: Incorrect packet count");
            errors = errors + 1;

        end

        // Test 5: FIFO completely drained
        if (fifo_empty === 1'b1 &&
            fifo_count === 5'd0)

            $display("PASS: FIFO empty");

        else begin

            $display("FAIL: FIFO not empty");
            errors = errors + 1;

        end

        // Test 6: Return to idle
        if (packet_busy === 1'b0 &&
            uart_busy === 1'b0 &&
            tx === 1'b1)

            $display("PASS: System returned to idle");

        else begin

            $display("FAIL: System not idle");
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