`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 06:57:55 PM
// Design Name: 
// Module Name: sensor_fifo_tb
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


module sensor_fifo_tb;

    reg clk;
    reg reset;
    reg write_en;
    reg read_en;
    reg [127:0] data_in;

    wire [127:0] data_out;
    wire read_valid;
    wire full;
    wire empty;
    wire overflow;
    wire underflow;
    wire [4:0] count;

    integer errors;
    integer i;

    // Generate 100 MHz clock
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    sensor_fifo #(
        .DATA_WIDTH(128),
        .ADDR_WIDTH(4)
    ) dut (
        .clk(clk),
        .reset(reset),
        .write_en(write_en),
        .data_in(data_in),
        .read_en(read_en),
        .data_out(data_out),
        .read_valid(read_valid),
        .full(full),
        .empty(empty),
        .overflow(overflow),
        .underflow(underflow),
        .count(count)
    );

    // Write data
    task push;
        input [127:0] value;
        begin
            #2;
            data_in = value;
            write_en = 1;

            #10;
            write_en = 0;
            #8;
        end
    endtask

    // Read and verify data
    task pop;
        input [127:0] expected;
        begin
            #2;
            read_en = 1;

            #10;
            read_en = 0;

            if (data_out === expected &&
                read_valid === 1'b1)
                $display("PASS: Read data = %h", data_out);
            else begin
                $display("FAIL: Expected %h, received %h",
                         expected, data_out);
                errors = errors + 1;
            end

            #8;
        end
    endtask

    // Verify FIFO status
    task check_status;
        input [4:0] expected_count;
        input expected_full;
        input expected_empty;

        begin

            if (count === expected_count &&
                full === expected_full &&
                empty === expected_empty)
                $display("PASS: Count=%0d Full=%b Empty=%b",
                         count, full, empty);
            else begin
                $display("FAIL: Incorrect FIFO status");
                errors = errors + 1;
            end

        end
    endtask

    initial begin

        $display("START: sensor_fifo_tb");

        errors = 0;
        reset = 1;
        write_en = 0;
        read_en = 0;
        data_in = 0;

        #20;
        reset = 0;

        // Test 1: Empty condition
        check_status(0, 0, 1);

        // Test 2: Write three entries
        push(128'hAA);
        push(128'hBB);
        push(128'hCC);

        check_status(3, 0, 0);

        // Test 3: FIFO ordering
        pop(128'hAA);
        pop(128'hBB);
        pop(128'hCC);

        check_status(0, 0, 1);

        // Test 4: Underflow
        #2;
        read_en = 1;

        #10;
        read_en = 0;

        if (underflow === 1'b1)
            $display("PASS: Underflow detected");
        else begin
            $display("FAIL: Underflow");
            errors = errors + 1;
        end

        #8;

        // Test 5: Fill FIFO
        for (i = 0; i < 16; i = i + 1)
            push(i);

        check_status(16, 1, 0);

        // Test 6: Overflow
        #2;
        data_in = 128'hFFFF;
        write_en = 1;

        #10;
        write_en = 0;

        if (overflow === 1'b1)
            $display("PASS: Overflow detected");
        else begin
            $display("FAIL: Overflow");
            errors = errors + 1;
        end

        #8;

        check_status(16, 1, 0);

        // Test 7: Simultaneous read/write
        #2;
        write_en = 1;
        read_en = 1;
        data_in = 128'd100;

        #10;
        write_en = 0;
        read_en = 0;

        if (data_out === 128'd0 &&
            read_valid === 1'b1 &&
            overflow === 1'b0 &&
            underflow === 1'b0)
            $display("PASS: Simultaneous read/write");
        else begin
            $display("FAIL: Simultaneous read/write");
            errors = errors + 1;
        end

        #8;

        check_status(16, 1, 0);

        // Test 8: Wraparound
        for (i = 1; i < 16; i = i + 1)
            pop(i);

        pop(128'd100);

        check_status(0, 0, 1);

        // Test 9: Complete sensor packet
        push(128'h123456789ABCDEF00123456789ABCDEF);
        pop(128'h123456789ABCDEF00123456789ABCDEF);

        check_status(0, 0, 1);

        // Test 10: Reset while FIFO contains data
        push(128'hAA);
        push(128'hBB);
        push(128'hCC);

        reset = 1;
        #20;
        reset = 0;

        check_status(0, 0, 1);

        $display("--------------------------------");
        $display("Test complete: %0d errors", errors);
        $display("--------------------------------");

        $finish;

    end

endmodule
