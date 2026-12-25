module single_cycle_top (
    input  wire        clk,
    input  wire        reset,
    output reg  [31:0] pc,
    output wire [31:0] instr,
    output wire [31:0] alu_result,
    output reg  [31:0] cycle_count,
    output reg  [31:0] inst_retired
);

    // Control signals
    wire        reg_write;
    wire        alu_src;
    wire        mem_read;
    wire        mem_write;
    wire        mem_to_reg;
    wire        branch;
    wire [3:0]  alu_ctrl;

    // Datapath wires
    wire [31:0] read_data1;
    wire [31:0] read_data2;
    wire [31:0] alu_in_b;
    wire        zero;
    wire [31:0] mem_read_data;
    wire [31:0] write_back_data;
    reg  [31:0] imm_ext;
    wire [31:0] pc_plus_4;
    wire [31:0] pc_branch;
    wire [31:0] pc_next;

    // 1. Instruction Fetch
    imem u_imem (
        .addr(pc),
        .instr(instr)
    );

    // 2. Main Control & ALU Control
    control u_control (
        .opcode(instr[6:0]),
        .funct3(instr[14:12]),
        .funct7(instr[31:25]),
        .reg_write(reg_write),
        .alu_src(alu_src),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .mem_to_reg(mem_to_reg),
        .branch(branch),
        .alu_ctrl(alu_ctrl)
    );

    // 3. Immediate Generator (I-type, S-type, B-type)
    always @(*) begin
        case (instr[6:0])
            7'b0010011, // ADDI
            7'b0000011: // LW
                imm_ext = {{20{instr[31]}}, instr[31:20]};
            7'b0100011: // SW
                imm_ext = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            7'b1100011: // BEQ
                imm_ext = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            default:
                imm_ext = 32'd0;
        endcase
    end

    // 4. Register File
    regfile u_regfile (
        .clk(clk),
        .reset(reset),
        .reg_write(reg_write),
        .rs1(instr[19:15]),
        .rs2(instr[24:20]),
        .rd(instr[11:7]),
        .write_data(write_back_data),
        .read_data1(read_data1),
        .read_data2(read_data2)
    );

    // 5. ALU & Operand Mux
    assign alu_in_b = alu_src ? imm_ext : read_data2;

    alu u_alu (
        .a(read_data1),
        .b(alu_in_b),
        .alu_ctrl(alu_ctrl),
        .result(alu_result),
        .zero(zero)
    );

    // 6. Data Memory & Write-Back Mux
    dmem u_dmem (
        .clk(clk),
        .mem_read(mem_read),
        .mem_write(mem_write),
        .addr(alu_result),
        .write_data(read_data2),
        .read_data(mem_read_data)
    );

    assign write_back_data = mem_to_reg ? mem_read_data : alu_result;

    // 7. Next PC Logic
    assign pc_plus_4 = pc + 32'd4;
    assign pc_branch = pc + imm_ext;
    assign pc_next   = (branch && zero) ? pc_branch : pc_plus_4;

    // 8. PC & Performance Counters Update
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            pc           <= 32'd0;
            cycle_count  <= 32'd0;
            inst_retired <= 32'd0;
        end else begin
            pc          <= pc_next;
            cycle_count <= cycle_count + 32'd1;
            // Count every non-NOP instruction retired
            if (instr != 32'h00000013) begin
                inst_retired <= inst_retired + 32'd1;
            end
        end
    end

endmodule