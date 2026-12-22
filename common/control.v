module control (
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,
    output reg        reg_write,
    output reg        alu_src,
    output reg        mem_read,
    output reg        mem_write,
    output reg        mem_to_reg,
    output reg        branch,
    output reg  [3:0] alu_ctrl
);

    // RISC-V Opcodes
    localparam OP_RTYPE  = 7'b0110011; // ADD, SUB, AND, OR, SLT
    localparam OP_ITYPE  = 7'b0010011; // ADDI
    localparam OP_LOAD   = 7'b0000011; // LW
    localparam OP_STORE  = 7'b0100011; // SW
    localparam OP_BRANCH = 7'b1100011; // BEQ

    // ALU Control Codes (matching Member 1's alu.v)
    localparam ALU_AND = 4'b0000;
    localparam ALU_OR  = 4'b0001;
    localparam ALU_ADD = 4'b0010;
    localparam ALU_SUB = 4'b0110;
    localparam ALU_SLT = 4'b0111;

    always @(*) begin
        // Safe defaults
        reg_write  = 1'b0;
        alu_src    = 1'b0;
        mem_read   = 1'b0;
        mem_write  = 1'b0;
        mem_to_reg = 1'b0;
        branch     = 1'b0;
        alu_ctrl   = ALU_ADD;

        case (opcode)
            OP_RTYPE: begin
                reg_write = 1'b1;
                case (funct3)
                    3'b000:  alu_ctrl = (funct7[5]) ? ALU_SUB : ALU_ADD;
                    3'b111:  alu_ctrl = ALU_AND;
                    3'b110:  alu_ctrl = ALU_OR;
                    3'b010:  alu_ctrl = ALU_SLT;
                    default: alu_ctrl = ALU_ADD;
                endcase
            end

            OP_ITYPE: begin
                reg_write = 1'b1;
                alu_src   = 1'b1;
                alu_ctrl  = ALU_ADD;
            end

            OP_LOAD: begin
                reg_write  = 1'b1;
                alu_src    = 1'b1;
                mem_read   = 1'b1;
                mem_to_reg = 1'b1;
                alu_ctrl   = ALU_ADD;
            end

            OP_STORE: begin
                alu_src   = 1'b1;
                mem_write = 1'b1;
                alu_ctrl  = ALU_ADD;
            end

            OP_BRANCH: begin
                branch   = 1'b1;
                alu_ctrl = ALU_SUB;
            end

            default: begin
                // Keeps safe NOP defaults
            end
        endcase
    end

endmodule