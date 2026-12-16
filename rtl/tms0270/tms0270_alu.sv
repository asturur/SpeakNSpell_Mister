// SPDX-License-Identifier: BSD-3-Clause
// Author: Andrea Bogazzi
// Derived from MAME tms0270, tms0980 and tms1k_base by hap and Wilbert Pol.

// TI US 4,074,355, Figs. 10–12 and 15–16.
module tms0270_alu (
	input            clk, reset, dispatch, read_ram,
	input            operands, store, writeback,
	input     [21:0] ip,
	input     [19:0] m,
	input      [3:0] constant4, ck,
	output reg [3:0] a, x, y,
	output reg       status
);

reg add_latch, xda, sbit, rbit;
always @(posedge clk) begin
	if (reset) begin
		x <= 0;
		add_latch <= 0;
		xda <= 0;
		sbit <= 0;
		rbit <= 0;
	end else if (dispatch) begin
		if (ip[20]) x <= constant4;          // LDX
		if (ip[19]) x[2:0] <= ~x[2:0];     // COMX
		if (ip[18]) x[3] <= ~x[3];         // COMX8
		if (ip[11]) add_latch <= 1;         // SAL
		if (ip[15]) add_latch <= 0;         // RETN
		xda <= ip[12];
		sbit <= ip[16];
		rbit <= ip[10];
	end
end

// The DAM column is read in parallel with the selected RAM column.
// X8 selects that same DAM nibble for every row in the upper half.
reg [3:0] ram [0:127];
reg [3:0] dam [0:15];
reg [3:0] ram_q, dam_q;
wire [6:0] address = {x[2:0], y};
wire [3:0] mem = x[3] ? dam_q : ram_q;
always @(posedge clk) if (read_ram) begin
	ram_q <= ram[address];
	dam_q <= dam[y];
end

// Table I lists the pass gates feeding the two adder inputs.
reg [3:0] p, n;
reg cin, carry, eac;
always @(posedge clk) if (operands) begin
	p <= ({4{m[0]}} & ~dam_q) | ({4{m[1]}} & dam_q) | ({4{m[6]}} & ck) |
	     ({4{m[7]}} & y) | ({4{m[8]}} & mem);
	n <= ({4{m[9]}} & a) | ({4{m[10]}} & ~a) | ({4{m[11]}} & mem) |
	     {4{m[12]}} | ({4{m[13]}} & ck);
	cin <= m[18] || (m[16] && eac);
end

wire [4:0] sum = {1'b0, p} + {1'b0, n} + {4'd0, cin};
wire sse = m[5];
wire special = sse ? carry || (add_latch && sum[4]) : eac;
wire cme = m[17] && (special == add_latch);
wire store_a = m[19] || cme;
wire [3:0] value = store_a ? a : m[4] ? ck : mem;
wire [3:0] result = sbit ? value | ~ck : rbit ? value & ck : value;

// Clear during the first fetch at the board's 20 MHz system clock.
reg [7:0] clear_addr;
always @(posedge clk) begin
	if (reset) clear_addr <= 0;
	else if (!clear_addr[7]) begin
		ram[clear_addr[6:0]] <= 0;
		if (clear_addr < 16) dam[clear_addr[3:0]] <= 0;
		clear_addr <= clear_addr + 1'b1;
	end else if (store && (store_a || m[4] || sbit || rbit)) begin
		if (x[3] || xda) dam[y] <= result;
		else ram[address] <= result;
	end
end

// SSE samples the preceding carry. Preserve the old A and Y through
// the memory write, including simultaneous store and increment.
always @(posedge clk) begin
	if (reset) begin
		a <= 0;
		y <= 0;
		status <= 1;
		carry <= 0;
		eac <= 0;
	end else if (store) begin
		eac <= special;
	end else if (writeback) begin
		status <= (!m[15] || sum[4]) && (!m[14] || n != p);
		carry <= sum[4];
		if (m[2]) y <= sum[3:0];
		if (m[3]) a <= sum[3:0];
	end else if (dispatch) begin
		if (ip[21]) eac <= 1; // SEAC
		if (ip[13]) eac <= 0; // REAC
	end
end
endmodule
