// SPDX-License-Identifier: BSD-3-Clause
// TMS0270 controller. Behaviour based on MAME tms0270, tms0980 and
// tms1k_base (copyright holders hap and Wilbert Pol, BSD-3-Clause).
// See doc/CHIPS.md for the image layout.
module tms0270 (
	input             clk,
	input             reset,
	input             ce,
	input             wr,
	input      [14:0] addr,
	input       [7:0] data,
	input       [4:0] k,
	output reg [15:0] r,
	output reg [15:0] o,
	output reg  [3:0] ctl,
	output reg        pdc,
	input       [3:0] ctl_in
);

// Assemble consecutive bytes before writing each full word. This allows
// the program and decode tables to use synchronous FPGA block RAM.
reg [8:0] rom [0:2047];
reg [21:0] ipla [0:511];
reg [21:0] mpla [0:63];
reg [15:0] opla [0:63];
reg [7:0] lo, mid;
always @(posedge clk) if (wr) begin
	if (!addr[0]) lo <= data;
	if (addr[1:0] == 1) mid <= data;
	if (addr[14:12] == 4 && addr[0]) rom[addr[11:1]] <= {lo[0], data};
	if (addr[14:11] == 4'ha && addr[1:0] == 2) ipla[addr[10:2]] <= {data[5:0], mid, lo};
	if (addr[14:8] == 7'h58 && addr[1:0] == 2) mpla[addr[7:2]] <= {data[5:0], mid, lo};
	if (addr[14:7] == 8'hb2 && addr[0]) opla[addr[6:1]] <= {data, lo};
end

reg [3:0] a, x, y, pa, pb, o_low;
reg [5:0] o_index;
reg [6:0] pc, sr;
reg status, call_latch, bl, add, carry, eac;
reg [2:0] phase;
reg [8:0] op;
reg [21:0] ip, micro;
wire direct = ip[6] && (!op[8] || bl);
wire [21:0] m = direct || |op[8:6] ? micro : 22'b0;
wire [3:0] c4 = {op[0], op[1], op[2], op[3]};
wire fb = pc == 63 ? 1'b1 : pc == 127 ? 1'b0 : pc[6] == pc[5];
wire [6:0] next_pc = {pc[5:0], fb};

// The cascaded reads settle within three system clocks. Commit one
// instruction every six CPU ticks, including branch and return effects.
always @(posedge clk) begin
	op <= rom[{pa, pc}];
	ip <= ipla[op];
	micro <= mpla[direct ? op[5:0] : ip[5:0]];
	if (!r[12]) o <= opla[o_index];
end

// The upper half of the address space mirrors the 16 DAM nibbles.
reg [3:0] ram [0:127];
reg [3:0] dam [0:15];
wire [3:0] d = dam[y];
wire [3:0] mem = x[3] ? d : ram[{x[2:0], y}];
wire [3:0] pins = r[12] ? (r[11] ? a : ctl_in) : (k[4] ? 4'hf : k[3:0]);
wire [3:0] ck = op[8:3] == 6'h01 ? pins :
                !op[8] && op[6:3] == 4'h4 ? ~(4'b1 << c4[3:2]) :
                !op[8] && op[6] ? c4 : 4'd0;

// PLA terms gate sources onto the positive and negative ALU buses.
wire [3:0] p = ({4{m[0]}} & ~d) | ({4{m[1]}} & d) | ({4{m[6]}} & ck) |
               ({4{m[7]}} & y) | ({4{m[8]}} & mem);
wire [3:0] n = ({4{m[9]}} & a) | ({4{m[10]}} & ~a) | ({4{m[11]}} & mem) |
               {4{m[12]}} | ({4{m[13]}} & ck);
wire cin = m[18] || (m[16] && eac);
wire [4:0] sum = {1'b0, p} + {1'b0, n} + {4'd0, cin};
wire next_eac = m[5] ? carry || (add && sum[4]) : eac;
wire store_a = m[19] || (m[17] && next_eac == add);
wire [3:0] value = store_a ? a : m[4] ? ck : mem;
wire [3:0] result = ip[16] ? value | ~ck : ip[10] ? value & ck : value;
wire execute = ce && phase == 5;

// Clear RAM on power-up during the initial fetch (375 system clocks).
reg [7:0] clear_addr;
always @(posedge clk) begin
	if (reset) clear_addr <= 0;
	else if (!clear_addr[7]) begin
		ram[clear_addr[6:0]] <= 0;
		if (clear_addr < 16) dam[clear_addr[3:0]] <= 0;
		clear_addr <= clear_addr + 1'b1;
	end else if (execute && (store_a || m[4] || ip[16] || ip[10])) begin
		if (x[3] || ip[12]) dam[y] <= result;
		else ram[{x[2:0], y}] <= result;
	end
end

always @(posedge clk) begin
	if (reset) begin
		phase <= 0;
		pc <= 0;
		sr <= 0;
		pa <= 15;
		pb <= 15;
		a <= 0;
		x <= 0;
		y <= 0;
		status <= 1;
		call_latch <= 0;
		add <= 0;
		bl <= 0;
		carry <= 0;
		eac <= 0;
		r <= 0;
		o_index <= 0;
		o_low <= 0;
		ctl <= 0;
		pdc <= 0;
	end else begin
		// Hold CTL and PDC while the shared pins drive the display.
		if (r[12]) begin
			if (r[11]) ctl <= a;
			pdc <= r[10];
		end
		if (ce) phase <= execute ? 0 : phase + 1'b1;
		if (execute) begin
			pc <= next_pc;
			if (op[8] && status) begin
				pc <= op[6:0];
				if (!call_latch) pa <= pb;
				if (op[7]) begin
					if (!call_latch) sr <= next_pc;
					call_latch <= 1;
					pb <= pa;
				end
			end
			if (ip[15]) begin // RETN
				if (call_latch) pc <= sr;
				pa <= pb;
				call_latch <= 0;
				add <= 0;
				bl <= 0;
			end

			status <= (!m[15] || sum[4]) && (!m[14] || n != p);
			carry <= sum[4];
			eac <= ip[13] ? 1'b0 : ip[21] ? 1'b1 : next_eac;
			if (m[2]) y <= sum[3:0];
			if (m[3]) a <= sum[3:0];
			if (ip[7]) pb <= c4;
			if (ip[8]) bl <= 1;
			if (ip[11]) add <= 1;
			if (ip[20]) x <= c4;
			if (ip[19]) x[2:0] <= ~x[2:0];
			if (ip[18]) x[3] <= ~x[3];
			if (ip[14]) r[y] <= 1;
			if (m[20]) r[y] <= 0;
			if (ip[17]) begin // TDO
				if (status) o_low <= a;
				else o_index <= {a[1:0], o_low};
			end
		end
	end
end
endmodule
