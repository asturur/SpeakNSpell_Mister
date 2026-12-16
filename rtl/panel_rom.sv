// One replaceable panel. Port A receives MiSTer file slot 3, port B
// supplies the pixel and its key mask in step with the tiled boot panel.
module panel_rom (
	input          io_clk,
	input          download, clear, wr,
	input   [26:0] addr,
	input    [7:0] data,
	input          clk,
	input          frame_start,
	input   [16:0] pixel_addr,
	output reg     enabled = 0,
	output         cap,
	output reg [23:0] rgb
);

`include "rtl/crc_byte.svh"
localparam [26:0] PIXELS = 4 + 64*3;
localparam [26:0] TRAILER = PIXELS + 320*224;
localparam [26:0] FILE_SIZE = TRAILER + 4;

reg [6:0] pixels [0:320*224-1];
reg [23:0] palette [0:63];
reg [16:0] count = 0;
reg [31:0] crc = '1;
reg [31:0] magic;
reg [15:0] pair;
reg [1:0] channel = 0;
reg [5:0] entry = 0;
reg loading = 0, bad = 0, valid = 0;

always @(posedge io_clk) begin
	loading <= download;
	if (download || clear) valid <= 0;
	else if (loading) begin
		// CRC includes its little-endian trailer, giving a fixed residue.
		valid <= !bad && {10'b0, count} == FILE_SIZE &&
		         magic == 32'h534e5031 && ~crc == 32'h2144df1c;
	end
	if (!download) begin
		count <= 0;
		crc <= '1;
		bad <= 0;
		channel <= 0;
		entry <= 0;
	end else if (wr) begin
		if (addr != {10'b0, count} || addr >= FILE_SIZE) bad <= 1;
		count <= count + 1'b1;
		crc <= crc_byte(crc, data);
		if (addr < 4) magic <= {magic[23:0], data};
		else if (addr < PIXELS) begin
			pair <= {pair[7:0], data};
			if (channel == 2) begin
				palette[entry] <= {pair, data};
				entry <= entry + 1'b1;
				channel <= 0;
			end else channel <= channel + 1'b1;
		end else if (addr < TRAILER && data[7]) bad <= 1;
	end
end

wire [16:0] offset = addr[16:0] - PIXELS[16:0];
always @(posedge io_clk)
	if (download && wr && addr >= PIXELS && addr < TRAILER)
		pixels[offset] <= data[6:0];

reg ready_meta = 0, ready = 0;
reg [6:0] pixel;
always @(posedge clk) begin
	ready_meta <= valid;
	ready <= ready_meta;
	if (!ready) enabled <= 0;
	else if (frame_start) enabled <= 1;
	pixel <= pixels[pixel_addr];
	rgb <= palette[pixel[5:0]];
end
assign cap = pixel[6];

endmodule
