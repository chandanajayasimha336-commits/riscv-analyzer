module imem (
    input  wire [31:0] addr,
    output wire [31:0] instr
);

    reg [31:0] memory [0:255];
    integer i;

    initial begin
        // Initialize all instructions to RISC-V NOP (addi x0, x0, 0)
        for (i = 0; i < 256; i = i + 1) begin
            memory[i] = 32'h00000013;
        end
        // Load program machine code if program.hex exists
        $readmemh("program.hex", memory);
    end

    // Word-aligned instruction fetch
    assign instr = memory[addr[9:2]];

endmodule