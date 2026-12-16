// SPDX-License-Identifier: BSD-3-Clause
// Author: Andrea Bogazzi
// Derived from MAME tms0270, tms0980 and tms1k_base by hap and Wilbert Pol.

// TI US 4,189,779, Figs. 15–18.
module tms0270_io (
	input             clk, reset, dispatch, store,
	input             wr,
	input       [5:0] index,
	input      [15:0] data,
	input             setr, rstr, tdo, status,
	input       [3:0] a, y,
	input       [4:0] k,
	output      [3:0] pins,
	output reg [15:0] r, o,
	output      [3:0] ctl,
	output            pdc,
	input       [3:0] ctl_in
);

reg set_digit, transfer;
reg [3:0] low;
reg [5:0] character;
reg [15:0] opla [0:63];
always @(posedge clk) begin
	if (wr) opla[index] <= data;
	if (!r[12]) o <= opla[character];
end

// TDO uses the status from the instruction preceding it.
always @(posedge clk) begin
	if (reset) begin
		set_digit <= 0;
		transfer <= 0;
		low <= 0;
		character <= 0;
		r <= 0;
	end else if (dispatch) begin
		set_digit <= setr;
		transfer <= tdo;
	end else if (store) begin
		if (rstr) r[y] <= 0;
		else if (set_digit) r[y] <= 1;
		if (transfer) begin
			if (status) low <= a;
			else character <= {a[1:0], low};
		end
	end
end

wire speech = r[12];
wire drive = speech && r[11];
assign pdc = speech && r[10];
assign ctl = drive ? a : 4'd0;
assign pins = speech ? (drive ? a : ctl_in) : (k[4] ? 4'hf : k[3:0]);
endmodule
