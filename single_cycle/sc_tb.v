`timescale 1ns/1ps

module sc_tb;
    reg         clk;
    reg         reset;
    wire [31:0] pc;
    wire [31:0] instr;
    wire [31:0] alu_result;
    wire [31:0] cycle_count;
    wire [31:0] inst_retired;

    integer csv_file;

    single_cycle_top u_dut (
        .clk(clk),
        .reset(reset),
        .pc(pc),
        .instr(instr),
        .alu_result(alu_result),
        .cycle_count(cycle_count),
        .inst_retired(inst_retired)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("sc_wave.vcd");
        $dumpvars(0, sc_tb);

        // Preload test program into imem
        // 0: addi x1, x0, 10   -> 0x00a00093
        // 1: addi x2, x0, 20   -> 0x01400113
        // 2: add  x3, x1, x2   -> 0x002081b3 (x3 = 30)
        // 3: sw   x3, 4(x0)    -> 0x00302223 (mem[1] = 30)
        // 4: lw   x4, 4(x0)    -> 0x00402203 (x4 = 30)
        // 5: beq  x3, x4, +8   -> 0x00418463 (branch taken -> skips instr 6)
        // 6: addi x5, x0, 99   -> 0x06300293 (skipped!)
        // 7: add  x6, x3, x4   -> 0x00418333 (x6 = 60)
        u_dut.u_imem.memory[0] = 32'h00a00093;
        u_dut.u_imem.memory[1] = 32'h01400113;
        u_dut.u_imem.memory[2] = 32'h002081b3;
        u_dut.u_imem.memory[3] = 32'h00302223;
        u_dut.u_imem.memory[4] = 32'h00402203;
        u_dut.u_imem.memory[5] = 32'h00418463;
        u_dut.u_imem.memory[6] = 32'h06300293;
        u_dut.u_imem.memory[7] = 32'h00418333;

        clk = 0;
        reset = 1;
        #12 reset = 0;

        // Run for 8 clock cycles
        #80;

        $display("Single-Cycle Finished | Cycles: %0d | Retired: %0d", cycle_count, inst_retired);

        // Export CSV metrics for Member 5's Python script
        csv_file = $fopen("sc_results.csv", "w");
        $fwrite(csv_file, "architecture,cycles,instructions,stalls,flushes\n");
        $fwrite(csv_file, "single_cycle,%0d,%0d,0,0\n", cycle_count, inst_retired);
        $fclose(csv_file);

        $finish;
    end
endmodule