`timescale 1ns/1ps

module pipe_tb;
    reg         clk;
    reg         reset;
    wire [31:0] pc;
    wire [31:0] ex_alu_result;
    wire [31:0] cycle_count;
    wire [31:0] inst_retired;
    wire [31:0] stall_count;
    wire [31:0] flush_count;

    integer csv_file;

    pipelined_top u_dut (
        .clk(clk),
        .reset(reset),
        .pc(pc),
        .ex_alu_result(ex_alu_result),
        .cycle_count(cycle_count),
        .inst_retired(inst_retired),
        .stall_count(stall_count),
        .flush_count(flush_count)
    );

    always #5 clk = ~clk;

    initial begin
        $dumpfile("pipe_wave.vcd");
        $dumpvars(0, pipe_tb);

        clk = 0;
        reset = 1;
        #12 reset = 0;

        // Run for 14 clock cycles (allows 7 instructions + pipeline fill/stalls/flushes to drain)
        #140;

        $display("Pipelined Finished | Cycles: %0d | Retired: %0d | Stalls: %0d | Flushes: %0d",
                 cycle_count, inst_retired, stall_count, flush_count);

        csv_file = $fopen("pipe_results.csv", "w");
        $fwrite(csv_file, "architecture,cycles,instructions,stalls,flushes\n");
        $fwrite(csv_file, "pipelined,%0d,%0d,%0d,%0d\n", cycle_count, inst_retired, stall_count, flush_count);
        $fclose(csv_file);

        $finish;
    end
endmodule