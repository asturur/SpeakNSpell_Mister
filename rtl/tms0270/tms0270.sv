// SPDX-License-Identifier: BSD-3-Clause
// Author: Andrea Bogazzi
// Derived from MAME tms0270, tms0980 and tms1k_base by hap and Wilbert Pol.

// TI US 4,074,355, Figs. 8, 18–24. One oscillator enable per slot.
// The ALU finishes the previous instruction during the next ROM fetch.
module tms0270 (
	input         clk, reset, ce,
	input         wr,
	input  [14:0] addr,
	input   [7:0] data,
	input   [4:0] k,
	output [15:0] r, o,
	output  [3:0] ctl,
	output        pdc,
	input   [3:0] ctl_in
);

reg [2:0] slot;
wire fetch     = ce && slot == 0; // phi1 + phi4
wire operands  = ce && slot == 1; // phi1
wire store     = ce && slot == 2; // phi5
wire writeback = ce && slot == 3; // phi6
wire dispatch  = ce && slot == 4; // phi2 + phi4
wire read_ram  = ce && slot == 5; // phi2 + phi3

always @(posedge clk) begin
	if (reset) slot <= 0;
	else if (ce) slot <= read_ram ? 3'd0 : slot + 1'b1;
end

// The image stores the program MSB first and the three PLAs LSB first.
reg [8:0] rom [0:2047];
reg [21:0] ipla [0:511];
reg [21:0] mpla [0:63];
reg [7:0] lo, mid;
always @(posedge clk) if (wr) begin
	if (!addr[0]) lo <= data;
	if (addr[1:0] == 1) mid <= data;
	if (addr[14:12] == 4 && addr[0]) rom[addr[11:1]] <= {lo[0], data};
	if (addr[14:11] == 4'ha && addr[1:0] == 2) ipla[addr[10:2]] <= {data[5:0], mid, lo};
	if (addr[14:8] == 7'h58 && addr[1:0] == 2) mpla[addr[7:2]] <= {data[5:0], mid, lo};
end

reg [6:0] pc, sr;
reg [3:0] pa, pb;
reg call_latch, bl;
wire status;
reg [8:0] op;
reg [21:0] ip, micro;
wire [3:0] constant4 = {op[0], op[1], op[2], op[3]};

// SBL lets a branch supply a microinstruction as well as a target.
wire direct = ip[6] && (!op[8] || bl);
reg micro_enable;
wire [21:0] m = micro_enable ? micro : 22'd0;
always @(posedge clk) begin
	if (fetch) op <= rom[{pa, pc}];
	if (operands) ip <= ipla[op];
	if (dispatch) micro <= mpla[direct ? op[5:0] : ip[5:0]];
end

wire ldp = ip[7];
wire sbl = ip[8];
wire retn = ip[15];
wire feedback = (pc[6] == pc[5]) ^ (&pc[5:0]);
wire [6:0] next_pc = {pc[5:0], feedback};
always @(posedge clk) begin
	if (reset) begin
		pc <= 0;
		sr <= 0;
		pa <= 15;
		pb <= 15;
		call_latch <= 0;
		bl <= 0;
		micro_enable <= 0;
	end else if (dispatch) begin
		micro_enable <= direct || |op[8:6];
		if (ldp) pb <= constant4;
		if (sbl) bl <= 1;
		pc <= next_pc;
		if (retn) begin
			if (call_latch) pc <= sr;
			pa <= pb;
			call_latch <= 0;
			bl <= 0;
		end else if (op[8] && status) begin
			pc <= op[6:0];
			if (!call_latch) pa <= pb;
			if (op[7]) begin
				if (!call_latch) sr <= next_pc;
				call_latch <= 1;
				pb <= pa;
			end
		end
	end
end

wire [3:0] a, x, y, pins;
reg [3:0] ck;
// The K input and immediate share the CK bus. Sample before op changes.
always @(posedge clk) if (fetch) begin
	if (op[8:3] == 6'h01) ck <= pins;
	else if (!op[8] && op[6:3] == 4'h4) ck <= ~(4'b1 << constant4[3:2]);
	else if (!op[8] && op[6]) ck <= constant4;
	else ck <= 0;
end

tms0270_alu alu(
    .clk       ( clk       ),
    .reset     ( reset     ),
    .dispatch  ( dispatch  ),
    .read_ram  ( read_ram  ),
    .operands  ( operands  ),
    .store     ( store     ),
    .writeback ( writeback ),
    .ip        ( ip        ),
    .m         ( m[19:0]   ),
    .constant4 ( constant4 ),
    .ck        ( ck        ),
    .a         ( a         ),
    .x         ( x         ),
    .y         ( y         ),
    .status    ( status    )
);

tms0270_io io(
    .clk      ( clk                                  ),
    .reset    ( reset                                ),
    .dispatch ( dispatch                             ),
    .store    ( store                                ),
    .wr       ( wr && addr[14:7] == 8'hb2 && addr[0] ),
    .index    ( addr[6:1]                            ),
    .data     ( {data, lo}                           ),
    .setr     ( ip[14]                               ),
    .rstr     ( m[20]                                ),
    .tdo      ( ip[17]                               ),
    .status   ( status                               ),
    .a        ( a                                    ),
    .y        ( y                                    ),
    .k        ( k                                    ),
    .pins     ( pins                                 ),
    .r        ( r                                    ),
    .o        ( o                                    ),
    .ctl      ( ctl                                  ),
    .pdc      ( pdc                                  ),
    .ctl_in   ( ctl_in                               )
);
endmodule
