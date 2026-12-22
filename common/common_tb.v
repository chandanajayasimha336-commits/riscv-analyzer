`timescale 1ns/1ps


module common_tb;
    reg         clk;
    reg         reset;
    reg         reg_write;
    reg  [4:0]  rs1, rs2, rd;
    reg  [31:0] write_data;
    wire [31:0] read_data1, read_data2;

    reg  [3:0]  alu_ctrl;
    wire [31:0] alu_result;
    wire        zero;

    regfile u_rf (
    .clk(clk), .reset(reset), .reg_write(reg_write),
    .rs1(rs1), .rs2(rs2), .rd(rd), .write_data(write_data),
    .read_data1(read_data1), .read_data2(read_data2)
    );

    alu u_alu (
    .a(read_data1), .b(read_data2), .alu_ctrl(alu_ctrl),
    .result(alu_result), .zero(zero)
    );
 
    always #5 clk = ~clk;

    initial begin
        $dumpfile("common_wave.vcd");
        $dumpvars(0, common_tb);

        clk = 0; reset = 1; reg_write = 0;
        rs1 = 0; rs2 = 0; rd = 0; write_data = 0; alu_ctrl = 4'b0010;
        #10 reset = 0;

        // 1. Try writing 99 to x0 (should stay 0)
        @(posedge clk); reg_write = 1; rd = 5'd0; write_data = 32'd99;
        // 2. Write 15 to x1
        @(posedge clk); rd = 5'd1; write_data = 32'd15;
        // 3. Write 10 to x2
        @(posedge clk); rd = 5'd2; write_data = 32'd10;
        @(posedge clk); reg_write = 0;

        // 4. Read x1 and x2, test ADD (15 + 10 = 25)
        rs1 = 5'd1; rs2 = 5'd2; alu_ctrl = 4'b0010; #10;
        // 5. Test SUB (15 - 10 = 5, zero = 0)
        alu_ctrl = 4'b0110; #10;
        // 6. Test SUB equal values (x1 - x1 = 0, zero = 1)
        rs2 = 5'd1; alu_ctrl = 4'b0110; #10;

        $finish;
    end
endmodule