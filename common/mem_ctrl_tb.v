`timescale 1ns/1ps

module mem_ctrl_tb;
    reg         clk;
    reg         mem_read, mem_write;
    reg  [31:0] addr, write_data;
    wire [31:0] read_data;

    reg  [6:0]  opcode;
    reg  [2:0]  funct3;
    reg  [6:0]  funct7;
    wire        reg_write, alu_src, ctrl_mem_read, ctrl_mem_write, mem_to_reg, branch;
    wire [3:0]  alu_ctrl;

    wire [31:0] instr;

    imem u_imem (.addr(addr), .instr(instr));

    dmem u_dmem (
        .clk(clk), .mem_read(mem_read), .mem_write(mem_write),
        .addr(addr), .write_data(write_data), .read_data(read_data)
    );

    control u_ctrl (
        .opcode(opcode), .funct3(funct3), .funct7(funct7),
        .reg_write(reg_write), .alu_src(alu_src),
        .mem_read(ctrl_mem_read), .mem_write(ctrl_mem_write),
        .mem_to_reg(mem_to_reg), .branch(branch), .alu_ctrl(alu_ctrl)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("mem_ctrl_wave.vcd");
        $dumpvars(0, mem_ctrl_tb);

        clk = 0; mem_read = 0; mem_write = 0; addr = 0; write_data = 0;
        opcode = 7'b0110011; funct3 = 3'b000; funct7 = 7'b0000000; #10;

        // 1. Test Data Memory: Write 42 to address 4, then read it back
        @(posedge clk); mem_write = 1; addr = 32'd4; write_data = 32'd42;
        @(posedge clk); mem_write = 0; mem_read = 1; #10;

        // 2. Test Control Unit: SUB (funct7 = 0100000 -> alu_ctrl = 0110)
        opcode = 7'b0110011; funct3 = 3'b000; funct7 = 7'b0100000; #10;

        // 3. Test Control Unit: LW (opcode = 0000011 -> mem_read=1, mem_to_reg=1)
        opcode = 7'b0000011; funct3 = 3'b010; funct7 = 7'b0000000; #10;

        // 4. Test Control Unit: BEQ (opcode = 1100011 -> branch=1, alu_ctrl=0110)
        opcode = 7'b1100011; funct3 = 3'b000; #10;

        $finish;
    end
endmodule