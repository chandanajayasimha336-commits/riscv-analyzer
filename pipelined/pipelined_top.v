module pipelined_top (
    input  wire        clk,
    input  wire        reset,
    output reg  [31:0] pc,
    output wire [31:0] ex_alu_result,
    output reg  [31:0] cycle_count,
    output reg  [31:0] inst_retired,
    output reg  [31:0] stall_count,
    output reg  [31:0] flush_count
);

    // ================= IF STAGE =================
    wire [31:0] if_instr;
    wire [31:0] pc_plus_4 = pc + 32'd4;
    wire [31:0] pc_next;
    wire        pc_write;
    wire        if_id_write;
    wire        branch_taken;
    wire [31:0] branch_target;

    assign pc_next = branch_taken ? branch_target : pc_plus_4;

    always @(posedge clk or posedge reset) begin
        if (reset)
            pc <= 32'd0;
        else if (pc_write)
            pc <= pc_next;
    end

    imem u_imem (
        .addr(pc),
        .instr(if_instr)
    );

    // ================= IF/ID PIPELINE REGISTER =================
    reg [31:0] if_id_pc;
    reg [31:0] if_id_instr;

    always @(posedge clk or posedge reset) begin
        if (reset || branch_taken) begin
            if_id_pc    <= 32'd0;
            if_id_instr <= 32'h00000013; // Flush to NOP
        end else if (if_id_write) begin
            if_id_pc    <= pc;
            if_id_instr <= if_instr;
        end
    end

    // ================= ID STAGE =================
    wire [4:0]  id_rs1 = if_id_instr[19:15];
    wire [4:0]  id_rs2 = if_id_instr[24:20];
    wire [4:0]  id_rd  = if_id_instr[11:7];

    wire        id_reg_write, id_alu_src, id_mem_read, id_mem_write, id_mem_to_reg, id_branch;
    wire [3:0]  id_alu_ctrl;
    wire [31:0] id_read_data1, id_read_data2;
    reg  [31:0] id_imm_ext;

    // WB signals declared early for regfile port connection
    wire        wb_reg_write;
    wire [4:0]  wb_rd;
    wire [31:0] wb_write_data;

    control u_control (
        .opcode(if_id_instr[6:0]),
        .funct3(if_id_instr[14:12]),
        .funct7(if_id_instr[31:25]),
        .reg_write(id_reg_write),
        .alu_src(id_alu_src),
        .mem_read(id_mem_read),
        .mem_write(id_mem_write),
        .mem_to_reg(id_mem_to_reg),
        .branch(id_branch),
        .alu_ctrl(id_alu_ctrl)
    );

    always @(*) begin
        case (if_id_instr[6:0])
            7'b0010011, // ADDI
            7'b0000011: // LW
                id_imm_ext = {{20{if_id_instr[31]}}, if_id_instr[31:20]};
            7'b0100011: // SW
                id_imm_ext = {{20{if_id_instr[31]}}, if_id_instr[31:25], if_id_instr[11:7]};
            7'b1100011: // BEQ
                id_imm_ext = {{19{if_id_instr[31]}}, if_id_instr[31], if_id_instr[7], if_id_instr[30:25], if_id_instr[11:8], 1'b0};
            default:
                id_imm_ext = 32'd0;
        endcase
    end

    regfile u_regfile (
        .clk(clk),
        .reset(reset),
        .reg_write(wb_reg_write),
        .rs1(id_rs1),
        .rs2(id_rs2),
        .rd(wb_rd),
        .write_data(wb_write_data),
        .read_data1(id_read_data1),
        .read_data2(id_read_data2)
    );

    // Hazard Detection Unit
    reg        id_ex_mem_read;
    reg [4:0]  id_ex_rd;
    wire       id_ex_flush;

    hazard_unit u_hazard (
        .id_ex_mem_read(id_ex_mem_read),
        .id_ex_rd(id_ex_rd),
        .if_id_rs1(id_rs1),
        .if_id_rs2(id_rs2),
        .pc_write(pc_write),
        .if_id_write(if_id_write),
        .id_ex_flush(id_ex_flush)
    );

    // ================= ID/EX PIPELINE REGISTER =================
    reg        id_ex_reg_write, id_ex_alu_src, id_ex_mem_write, id_ex_mem_to_reg, id_ex_branch;
    reg [3:0]  id_ex_alu_ctrl;
    reg [31:0] id_ex_pc, id_ex_read_data1, id_ex_read_data2, id_ex_imm_ext;
    reg [4:0]  id_ex_rs1, id_ex_rs2;
    reg [31:0] id_ex_instr;

    always @(posedge clk or posedge reset) begin
        if (reset || id_ex_flush || branch_taken) begin
            id_ex_reg_write  <= 1'b0;
            id_ex_alu_src    <= 1'b0;
            id_ex_mem_read   <= 1'b0;
            id_ex_mem_write  <= 1'b0;
            id_ex_mem_to_reg <= 1'b0;
            id_ex_branch     <= 1'b0;
            id_ex_alu_ctrl   <= 4'd0;
            id_ex_pc         <= 32'd0;
            id_ex_read_data1 <= 32'd0;
            id_ex_read_data2 <= 32'd0;
            id_ex_imm_ext    <= 32'd0;
            id_ex_rs1        <= 5'd0;
            id_ex_rs2        <= 5'd0;
            id_ex_rd         <= 5'd0;
            id_ex_instr      <= 32'h00000013;
        end else begin
            id_ex_reg_write  <= id_reg_write;
            id_ex_alu_src    <= id_alu_src;
            id_ex_mem_read   <= id_mem_read;
            id_ex_mem_write  <= id_mem_write;
            id_ex_mem_to_reg <= id_mem_to_reg;
            id_ex_branch     <= id_branch;
            id_ex_alu_ctrl   <= id_alu_ctrl;
            id_ex_pc         <= if_id_pc;
            id_ex_read_data1 <= id_read_data1;
            id_ex_read_data2 <= id_read_data2;
            id_ex_imm_ext    <= id_imm_ext;
            id_ex_rs1        <= id_rs1;
            id_ex_rs2        <= id_rs2;
            id_ex_rd         <= id_rd;
            id_ex_instr      <= if_id_instr;
        end
    end

    // ================= EX STAGE =================
    wire [1:0]  forward_a, forward_b;
    reg  [31:0] alu_in_a, forward_b_val;
    wire [31:0] alu_in_b;
    wire        ex_zero;

    // EX/MEM signals declared early for forwarding
    reg         ex_mem_reg_write;
    reg  [4:0]  ex_mem_rd;
    reg  [31:0] ex_mem_alu_result;

    forwarding_unit u_forward (
        .ex_mem_reg_write(ex_mem_reg_write),
        .ex_mem_rd(ex_mem_rd),
        .mem_wb_reg_write(wb_reg_write),
        .mem_wb_rd(wb_rd),
        .id_ex_rs1(id_ex_rs1),
        .id_ex_rs2(id_ex_rs2),
        .forward_a(forward_a),
        .forward_b(forward_b)
    );

    always @(*) begin
        case (forward_a)
            2'b00:   alu_in_a = id_ex_read_data1;
            2'b10:   alu_in_a = ex_mem_alu_result;
            2'b01:   alu_in_a = wb_write_data;
            default: alu_in_a = id_ex_read_data1;
        endcase

        case (forward_b)
            2'b00:   forward_b_val = id_ex_read_data2;
            2'b10:   forward_b_val = ex_mem_alu_result;
            2'b01:   forward_b_val = wb_write_data;
            default: forward_b_val = id_ex_read_data2;
        endcase
    end

    assign alu_in_b      = id_ex_alu_src ? id_ex_imm_ext : forward_b_val;
    assign branch_target = id_ex_pc + id_ex_imm_ext;
    assign branch_taken  = id_ex_branch && ex_zero;

    alu u_alu (
        .a(alu_in_a),
        .b(alu_in_b),
        .alu_ctrl(id_ex_alu_ctrl),
        .result(ex_alu_result),
        .zero(ex_zero)
    );

    // ================= EX/MEM PIPELINE REGISTER =================
    reg        ex_mem_mem_read, ex_mem_mem_write, ex_mem_mem_to_reg;
    reg [31:0] ex_mem_write_data;
    reg [31:0] ex_mem_instr;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            ex_mem_reg_write  <= 1'b0;
            ex_mem_mem_read   <= 1'b0;
            ex_mem_mem_write  <= 1'b0;
            ex_mem_mem_to_reg <= 1'b0;
            ex_mem_alu_result <= 32'd0;
            ex_mem_write_data <= 32'd0;
            ex_mem_rd         <= 5'd0;
            ex_mem_instr      <= 32'h00000013;
        end else begin
            ex_mem_reg_write  <= id_ex_reg_write;
            ex_mem_mem_read   <= id_ex_mem_read;
            ex_mem_mem_write  <= id_ex_mem_write;
            ex_mem_mem_to_reg <= id_ex_mem_to_reg;
            ex_mem_alu_result <= ex_alu_result;
            ex_mem_write_data <= forward_b_val;
            ex_mem_rd         <= id_ex_rd;
            ex_mem_instr      <= id_ex_instr;
        end
    end

    // ================= MEM STAGE =================
    wire [31:0] mem_read_data;

    dmem u_dmem (
        .clk(clk),
        .mem_read(ex_mem_mem_read),
        .mem_write(ex_mem_mem_write),
        .addr(ex_mem_alu_result),
        .write_data(ex_mem_write_data),
        .read_data(mem_read_data)
    );

    // ================= MEM/WB PIPELINE REGISTER =================
    reg        mem_wb_reg_write, mem_wb_mem_to_reg;
    reg [31:0] mem_wb_read_data, mem_wb_alu_result;
    reg [4:0]  mem_wb_rd;
    reg [31:0] mem_wb_instr;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            mem_wb_reg_write  <= 1'b0;
            mem_wb_mem_to_reg <= 1'b0;
            mem_wb_read_data  <= 32'd0;
            mem_wb_alu_result <= 32'd0;
            mem_wb_rd         <= 5'd0;
            mem_wb_instr      <= 32'h00000013;
        end else begin
            mem_wb_reg_write  <= ex_mem_reg_write;
            mem_wb_mem_to_reg <= ex_mem_mem_to_reg;
            mem_wb_read_data  <= mem_read_data;
            mem_wb_alu_result <= ex_mem_alu_result;
            mem_wb_rd         <= ex_mem_rd;
            mem_wb_instr      <= ex_mem_instr;
        end
    end

    // ================= WB STAGE =================
    assign wb_reg_write  = mem_wb_reg_write;
    assign wb_rd         = mem_wb_rd;
    assign wb_write_data = mem_wb_mem_to_reg ? mem_wb_read_data : mem_wb_alu_result;

    // ================= PERFORMANCE COUNTERS =================
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            cycle_count  <= 32'd0;
            inst_retired <= 32'd0;
            stall_count  <= 32'd0;
            flush_count  <= 32'd0;
        end else begin
            cycle_count <= cycle_count + 32'd1;
            if (!pc_write)
                stall_count <= stall_count + 32'd1;
            if (branch_taken)
                flush_count <= flush_count + 32'd2; // 2 wrong-path instructions flushed (IF/ID + ID/EX)
            if (mem_wb_instr != 32'h00000013)
                inst_retired <= inst_retired + 32'd1;
        end
    end

endmodule