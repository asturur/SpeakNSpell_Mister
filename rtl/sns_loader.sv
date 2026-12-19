// SPDX-License-Identifier: GPL-3.0-or-later
// Author: Andrea Bogazzi

// SNS1: 16-byte header, firmware with one or two voice banks, then SNP1.
// MiSTer can hold reset during a boot ROM transfer. Only the download
// strobe starts a new image, so a warm reset keeps the selected machine.
module sns_loader (
	input             clk, download, wr,
	input      [26:0] addr,
	input       [7:0] data,
	input             two_banks,
	output reg  [2:0] machine = 0,
	output reg        ready = 0,
	output            firmware_wr,
	output     [26:0] firmware_addr,
	output            panel_download,
	output     [26:0] panel_addr
);

localparam [26:0] HEADER = 27'd16;
localparam [26:0] PANEL_SIZE = 27'd71880;
wire [26:0] panel_base = HEADER + (two_banks ? 27'h9980 : 27'h5980);

reg [16:0] count = 0;
reg bad = 0;
reg [31:0] magic;
always @(posedge clk) begin
	if (!download) begin
		count <= 0;
		bad <= 0;
	end else if (wr) begin
		count <= count + 1'd1;
		if (addr < 4) magic <= {magic[23:0], data};
		if (addr == 4) begin
			machine <= data[2:0];
			if (magic != "SNS1" || data[7:3] != 0) bad <= 1;
		end
		if (addr != {10'd0, count} || addr >= panel_base + PANEL_SIZE)
			bad <= 1;
		ready <= !bad && addr == {10'd0, count} && addr == panel_base + PANEL_SIZE - 1'd1;
	end
end

assign firmware_addr = addr - HEADER;
assign firmware_wr = download && wr && !bad && addr >= HEADER && addr < panel_base;
assign panel_addr = addr - panel_base;
assign panel_download = download && !bad && addr >= panel_base;

endmodule
