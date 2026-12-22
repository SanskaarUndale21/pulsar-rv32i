/*
 * Pulsar RV32I: 5-stage pipelined RISC-V core
 *
 *   IF   instruction memory (synchronous block RAM) is addressed with the next PC
 *   ID   decode, register file read, hazard detection
 *   EX   ALU, branch/jump resolution, data memory address + store write
 *   MEM  load data returns from the synchronous data memory, alignment
 *   WB   register file write
 *
 * Hazards:
 *   - data: full forwarding from MEM and WB into EX, register file write-through in ID
 *   - load-use: one stall cycle (load in EX, consumer in ID)
 *   - control: branches and jumps resolve in EX; the wrong-path instruction in ID
 *     is squashed and fetch is redirected in the same cycle (1 cycle penalty)
 *
 * Implements the full RV32I base ISA except FENCE.I (Harvard memories).
 * FENCE is a no-op. ECALL/EBREAK raise `halt` (used by simulation).
 */
`default_nettype none

module pulsar_core (
    input  wire        clk,
    input  wire        rst,

    // instruction memory (synchronous read: data appears one cycle after the address)
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_rdata,

    // data memory / MMIO (synchronous read, write at the clock edge)
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire [3:0]  dmem_wstrb,     // byte enables, 0 = no write
    output wire        dmem_re,
    input  wire [31:0] dmem_rdata,     // valid in MEM for the access issued in EX

    output reg         halt,
    output wire        retire,         // an instruction completed this cycle

    // debug / trace (pipeline visualisation)
    output wire [31:0] dbg_pc_id,
    output wire [31:0] dbg_pc_ex,
    output wire [31:0] dbg_pc_mem,
    output wire [31:0] dbg_pc_wb,
    output wire [3:0]  dbg_valid,      // {wb, mem, ex, id}
    output wire        dbg_stall,
    output wire        dbg_flush,
    output wire [1:0]  dbg_fwd_a,
    output wire [1:0]  dbg_fwd_b
);
    // ------------------------------------------------------------------ opcodes
    localparam OP_LUI = 7'b0110111, OP_AUIPC = 7'b0010111, OP_JAL = 7'b1101111,
               OP_JALR = 7'b1100111, OP_BRANCH = 7'b1100011, OP_LOAD = 7'b0000011,
               OP_STORE = 7'b0100011, OP_IMM = 7'b0010011, OP_REG = 7'b0110011,
               OP_FENCE = 7'b0001111, OP_SYSTEM = 7'b1110011;

    localparam ALU_ADD = 4'd0, ALU_SUB = 4'd1, ALU_SLL = 4'd2, ALU_SLT = 4'd3, ALU_SLTU = 4'd4,
               ALU_XOR = 4'd5, ALU_SRL = 4'd6, ALU_SRA = 4'd7, ALU_OR = 4'd8, ALU_AND = 4'd9,
               ALU_B = 4'd10;   // pass operand B (LUI)

    localparam WB_ALU = 2'd0, WB_MEM = 2'd1, WB_PC4 = 2'd2;

    // ================================================================== IF / ID
    reg  [31:0] id_pc;
    reg         id_valid;
    wire        stall;
    wire        redirect;
    wire [31:0] redirect_pc;

    assign imem_addr = rst      ? 32'd0 :
                       redirect ? redirect_pc :
                       stall    ? id_pc :
                       id_valid ? id_pc + 32'd4 : 32'd0;

    always @(posedge clk) begin
        if (rst) begin
            id_pc    <= 32'd0;
            id_valid <= 1'b0;
        end else begin
            id_pc    <= imem_addr;       // the block RAM returns this address next cycle
            id_valid <= 1'b1;
        end
    end

    wire [31:0] instr  = imem_rdata;
    wire [6:0]  opcode = instr[6:0];
    wire [4:0]  rd     = instr[11:7];
    wire [2:0]  funct3 = instr[14:12];
    wire [4:0]  rs1    = instr[19:15];
    wire [4:0]  rs2    = instr[24:20];
    wire [6:0]  funct7 = instr[31:25];

    // immediates
    wire [31:0] imm_i = {{20{instr[31]}}, instr[31:20]};
    wire [31:0] imm_s = {{20{instr[31]}}, instr[31:25], instr[11:7]};
    wire [31:0] imm_b = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
    wire [31:0] imm_u = {instr[31:12], 12'd0};
    wire [31:0] imm_j = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};

    // ------------------------------------------------------------------ decode
    reg [31:0] d_imm;
    reg [3:0]  d_alu;
    reg        d_a_pc, d_b_imm, d_reg_write, d_mem_read, d_mem_write;
    reg        d_branch, d_jal, d_jalr, d_halt, d_use_rs1, d_use_rs2;
    reg [1:0]  d_wb;

    always @(*) begin
        d_imm = 32'd0; d_alu = ALU_ADD; d_a_pc = 1'b0; d_b_imm = 1'b0;
        d_reg_write = 1'b0; d_mem_read = 1'b0; d_mem_write = 1'b0;
        d_branch = 1'b0; d_jal = 1'b0; d_jalr = 1'b0; d_halt = 1'b0;
        d_use_rs1 = 1'b0; d_use_rs2 = 1'b0; d_wb = WB_ALU;
        case (opcode)
            OP_LUI:    begin d_imm = imm_u; d_alu = ALU_B; d_b_imm = 1'b1; d_reg_write = 1'b1; end
            OP_AUIPC:  begin d_imm = imm_u; d_a_pc = 1'b1; d_b_imm = 1'b1; d_reg_write = 1'b1; end
            OP_JAL:    begin d_imm = imm_j; d_jal = 1'b1; d_reg_write = 1'b1; d_wb = WB_PC4; end
            OP_JALR:   begin d_imm = imm_i; d_jalr = 1'b1; d_reg_write = 1'b1; d_wb = WB_PC4; d_use_rs1 = 1'b1; end
            OP_BRANCH: begin d_imm = imm_b; d_branch = 1'b1; d_use_rs1 = 1'b1; d_use_rs2 = 1'b1; end
            OP_LOAD:   begin d_imm = imm_i; d_b_imm = 1'b1; d_mem_read = 1'b1; d_reg_write = 1'b1;
                             d_wb = WB_MEM; d_use_rs1 = 1'b1; end
            OP_STORE:  begin d_imm = imm_s; d_b_imm = 1'b1; d_mem_write = 1'b1; d_use_rs1 = 1'b1; d_use_rs2 = 1'b1; end
            OP_IMM: begin
                d_imm = imm_i; d_b_imm = 1'b1; d_reg_write = 1'b1; d_use_rs1 = 1'b1;
                case (funct3)
                    3'b000: d_alu = ALU_ADD;
                    3'b001: d_alu = ALU_SLL;
                    3'b010: d_alu = ALU_SLT;
                    3'b011: d_alu = ALU_SLTU;
                    3'b100: d_alu = ALU_XOR;
                    3'b101: d_alu = funct7[5] ? ALU_SRA : ALU_SRL;
                    3'b110: d_alu = ALU_OR;
                    default: d_alu = ALU_AND;
                endcase
            end
            OP_REG: begin
                d_reg_write = 1'b1; d_use_rs1 = 1'b1; d_use_rs2 = 1'b1;
                case (funct3)
                    3'b000: d_alu = funct7[5] ? ALU_SUB : ALU_ADD;
                    3'b001: d_alu = ALU_SLL;
                    3'b010: d_alu = ALU_SLT;
                    3'b011: d_alu = ALU_SLTU;
                    3'b100: d_alu = ALU_XOR;
                    3'b101: d_alu = funct7[5] ? ALU_SRA : ALU_SRL;
                    3'b110: d_alu = ALU_OR;
                    default: d_alu = ALU_AND;
                endcase
            end
            OP_FENCE:  ;                                   // no-op on this in-order core
            OP_SYSTEM: d_halt = 1'b1;                      // ECALL / EBREAK
            default:   ;
        endcase
    end

    // ------------------------------------------------------------------ register file
    reg  [31:0] regs [0:31];          // x0 is never written and reads as zero
    wire        wb_we;
    wire [4:0]  wb_rd;
    wire [31:0] wb_data;

    // write-through: a value written in WB this cycle is visible to the read in ID
    wire [31:0] rf_rs1 = (rs1 == 5'd0) ? 32'd0 : (wb_we && wb_rd == rs1) ? wb_data : regs[rs1];
    wire [31:0] rf_rs2 = (rs2 == 5'd0) ? 32'd0 : (wb_we && wb_rd == rs2) ? wb_data : regs[rs2];

    always @(posedge clk)
        if (wb_we && wb_rd != 5'd0)
            regs[wb_rd] <= wb_data;

    integer ri;
    initial for (ri = 0; ri < 32; ri = ri + 1) regs[ri] = 32'd0;

    // ================================================================== ID / EX
    reg        ex_valid;
    reg [31:0] ex_pc, ex_rs1v, ex_rs2v, ex_imm;
    reg [4:0]  ex_rs1, ex_rs2, ex_rd;
    reg [3:0]  ex_alu;
    reg [2:0]  ex_funct3;
    reg        ex_a_pc, ex_b_imm, ex_reg_write, ex_mem_read, ex_mem_write;
    reg        ex_branch, ex_jal, ex_jalr, ex_halt;
    reg [1:0]  ex_wb;

    // load-use hazard: the load in EX produces a value the instruction in ID needs
    assign stall = id_valid && ex_valid && ex_mem_read && ex_rd != 5'd0 &&
                   ((d_use_rs1 && rs1 == ex_rd) || (d_use_rs2 && rs2 == ex_rd));

    wire id_to_ex = id_valid && !stall && !redirect && !halt && !ex_halt;

    always @(posedge clk) begin
        if (rst) begin
            ex_valid <= 1'b0;
        end else begin
            ex_valid     <= id_to_ex;
            ex_pc        <= id_pc;
            ex_rs1v      <= rf_rs1;
            ex_rs2v      <= rf_rs2;
            ex_imm       <= d_imm;
            ex_rs1       <= d_use_rs1 ? rs1 : 5'd0;
            ex_rs2       <= d_use_rs2 ? rs2 : 5'd0;
            ex_rd        <= rd;
            ex_alu       <= d_alu;
            ex_funct3    <= funct3;
            ex_a_pc      <= d_a_pc;
            ex_b_imm     <= d_b_imm;
            ex_reg_write <= id_to_ex && d_reg_write && rd != 5'd0;
            ex_mem_read  <= id_to_ex && d_mem_read;
            ex_mem_write <= id_to_ex && d_mem_write;
            ex_branch    <= id_to_ex && d_branch;
            ex_jal       <= id_to_ex && d_jal;
            ex_jalr      <= id_to_ex && d_jalr;
            ex_halt      <= id_to_ex && d_halt;
            ex_wb        <= d_wb;
        end
    end

    // ================================================================== EX
    // pipeline registers of later stages (declared here for forwarding)
    reg        mem_valid, mem_reg_write;
    reg [4:0]  mem_rd;
    reg [1:0]  mem_wb;
    reg [31:0] mem_alu, mem_pc4, mem_pc;
    reg [2:0]  mem_funct3;
    reg [1:0]  mem_off;
    wire [31:0] mem_result;

    reg        wb_valid, wb_reg_write;
    reg [4:0]  wb_rd_r;
    reg [31:0] wb_result, wb_pc;

    // forwarding: 2 = from MEM, 1 = from WB, 0 = register file value
    wire [1:0] fwd_a = (ex_rs1 != 5'd0 && mem_reg_write && mem_rd == ex_rs1) ? 2'd2 :
                       (ex_rs1 != 5'd0 && wb_reg_write  && wb_rd_r == ex_rs1) ? 2'd1 : 2'd0;
    wire [1:0] fwd_b = (ex_rs2 != 5'd0 && mem_reg_write && mem_rd == ex_rs2) ? 2'd2 :
                       (ex_rs2 != 5'd0 && wb_reg_write  && wb_rd_r == ex_rs2) ? 2'd1 : 2'd0;

    wire [31:0] rs1v = (fwd_a == 2'd2) ? mem_result : (fwd_a == 2'd1) ? wb_result : ex_rs1v;
    wire [31:0] rs2v = (fwd_b == 2'd2) ? mem_result : (fwd_b == 2'd1) ? wb_result : ex_rs2v;

    wire [31:0] op_a = ex_a_pc  ? ex_pc  : rs1v;
    wire [31:0] op_b = ex_b_imm ? ex_imm : rs2v;

    reg [31:0] alu_y;
    always @(*) begin
        case (ex_alu)
            ALU_ADD:  alu_y = op_a + op_b;
            ALU_SUB:  alu_y = op_a - op_b;
            ALU_SLL:  alu_y = op_a << op_b[4:0];
            ALU_SLT:  alu_y = {31'd0, $signed(op_a) < $signed(op_b)};
            ALU_SLTU: alu_y = {31'd0, op_a < op_b};
            ALU_XOR:  alu_y = op_a ^ op_b;
            ALU_SRL:  alu_y = op_a >> op_b[4:0];
            ALU_SRA:  alu_y = $signed(op_a) >>> op_b[4:0];
            ALU_OR:   alu_y = op_a | op_b;
            ALU_AND:  alu_y = op_a & op_b;
            ALU_B:    alu_y = op_b;
            default:  alu_y = 32'd0;
        endcase
    end

    // branch condition
    reg take;
    always @(*) begin
        case (ex_funct3)
            3'b000:  take = (rs1v == rs2v);                       // BEQ
            3'b001:  take = (rs1v != rs2v);                       // BNE
            3'b100:  take = ($signed(rs1v) <  $signed(rs2v));     // BLT
            3'b101:  take = ($signed(rs1v) >= $signed(rs2v));     // BGE
            3'b110:  take = (rs1v <  rs2v);                       // BLTU
            3'b111:  take = (rs1v >= rs2v);                       // BGEU
            default: take = 1'b0;
        endcase
    end

    assign redirect    = ex_valid && (ex_jal || ex_jalr || (ex_branch && take));
    assign redirect_pc = ex_jalr ? ((rs1v + ex_imm) & ~32'd1) : (ex_pc + ex_imm);

    // data memory access is issued from EX
    wire [31:0] addr = alu_y;
    wire [1:0]  off  = addr[1:0];
    assign dmem_addr  = {addr[31:2], 2'b00};
    assign dmem_re    = ex_mem_read;
    assign dmem_wdata = (ex_funct3[1:0] == 2'b00) ? {4{rs2v[7:0]}} :
                        (ex_funct3[1:0] == 2'b01) ? {2{rs2v[15:0]}} : rs2v;
    assign dmem_wstrb = !ex_mem_write ? 4'b0000 :
                        (ex_funct3[1:0] == 2'b00) ? (4'b0001 << off) :
                        (ex_funct3[1:0] == 2'b01) ? (off[1] ? 4'b1100 : 4'b0011) : 4'b1111;

    always @(posedge clk) begin
        if (rst)
            halt <= 1'b0;
        else if (ex_halt)
            halt <= 1'b1;
    end

    // ================================================================== EX / MEM
    always @(posedge clk) begin
        if (rst) begin
            mem_valid     <= 1'b0;
            mem_reg_write <= 1'b0;
        end else begin
            mem_valid     <= ex_valid;
            mem_reg_write <= ex_reg_write;
            mem_rd        <= ex_rd;
            mem_wb        <= ex_wb;
            mem_alu       <= alu_y;
            mem_pc4       <= ex_pc + 32'd4;
            mem_pc        <= ex_pc;
            mem_funct3    <= ex_funct3;
            mem_off       <= off;
        end
    end

    // ================================================================== MEM: load alignment
    wire [31:0] shifted = dmem_rdata >> {mem_off, 3'b000};
    reg  [31:0] load_v;
    always @(*) begin
        case (mem_funct3)
            3'b000:  load_v = {{24{shifted[7]}},  shifted[7:0]};    // LB
            3'b001:  load_v = {{16{shifted[15]}}, shifted[15:0]};   // LH
            3'b100:  load_v = {24'd0, shifted[7:0]};                // LBU
            3'b101:  load_v = {16'd0, shifted[15:0]};               // LHU
            default: load_v = dmem_rdata;                           // LW
        endcase
    end
    assign mem_result = (mem_wb == WB_MEM) ? load_v : (mem_wb == WB_PC4) ? mem_pc4 : mem_alu;

    // ================================================================== MEM / WB
    always @(posedge clk) begin
        if (rst) begin
            wb_valid     <= 1'b0;
            wb_reg_write <= 1'b0;
        end else begin
            wb_valid     <= mem_valid;
            wb_reg_write <= mem_reg_write;
            wb_rd_r      <= mem_rd;
            wb_result    <= mem_result;
            wb_pc        <= mem_pc;
        end
    end

    assign wb_we   = wb_reg_write;
    assign wb_rd   = wb_rd_r;
    assign wb_data = wb_result;
    assign retire  = wb_valid;

    // ------------------------------------------------------------------ debug
    assign dbg_pc_id  = id_pc;
    assign dbg_pc_ex  = ex_pc;
    assign dbg_pc_mem = mem_pc;
    assign dbg_pc_wb  = wb_pc;
    assign dbg_valid  = {wb_valid, mem_valid, ex_valid, id_valid};
    assign dbg_stall  = stall;
    assign dbg_flush  = redirect;
    assign dbg_fwd_a  = fwd_a;
    assign dbg_fwd_b  = fwd_b;
endmodule
