module regfile (
    input  wire        clk,
    input  wire        reset,
    input  wire        reg_write,
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    input  wire [4:0]  rd,
    input  wire [31:0] write_data,
    output wire [31:0] read_data1,
    output wire [31:0] read_data2
);

    reg [31:0] registers [0:31];
    integer i;

    // Synchronous write and reset
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            for (i = 0; i < 32; i = i + 1) begin
                registers[i] <= 32'd0;
            end
        end else if (reg_write && (rd != 5'd0)) begin
            // x0 must remain hardwired to 0
            registers[rd] <= write_data;
        end
    end

    // Asynchronous reads (with internal write-through support for pipelining)
    assign read_data1 = (rs1 == 5'd0) ? 32'd0 :
                        ((reg_write && (rd == rs1)) ? write_data : registers[rs1]);

    assign read_data2 = (rs2 == 5'd0) ? 32'd0 :
                        ((reg_write && (rd == rs2)) ? write_data : registers[rs2]);

endmodule