// 320 x 224 at 40 MHz / (6 * 424 * 262) = 60.01 Hz.
// The MiSTer video mixer handles forced line doubling.
module vfd_video (
	input          clk,
	input  [143:0] digits,
	input          eight_digits, read_mode,
	input          io_clk, panel_download, panel_clear, io_wr,
	input   [26:0] io_addr,
	input    [7:0] io_data,
	input    [5:0] focus,
	input   [39:0] pressed,
	output         ce_pix,
	output         hs,
	output         vs,
	output         hblank, vblank,
	output  [23:0] rgb
);

`include "rtl/panel/layout.svh"
reg eight_grids = 0, reading = 0;
// Read has ten positions in the same 270 pixels. Keep a 30-pixel
// ROM stride for every stencil, using just the first 27 columns for Read.
wire [4:0] pitch = reading ? READ_DIGIT_W : DIGIT_W;
wire [8:0] glass_x = eight_grids ? US_VFD_X : VFD_X;
wire [8:0] glass_end = eight_grids ? US_VFD_X + 9'd8*DIGIT_W : VFD_X + 9'd9*DIGIT_W;
localparam [8:0] KEY_END = KEY_X + 9'd10*KEY_W;
localparam [8:0] PITCH_Y = {4'd0,KEY_H};
localparam [8:0] ROW1 = KEY_Y + PITCH_Y, ROW2 = ROW1 + PITCH_Y, ROW3 = ROW2 + PITCH_Y;

reg [2:0] phase = 0;
reg [8:0] h = 0, y = 0;
wire tick = phase == 0;
wire hb = h >= 320;
wire vb = y >= 224;
wire active = !hb && !vb;
wire hsync = h >= 344 && h < 376;
// Transition VS inside the line, before HS. Both signs of the JTFRAME
// horizontal offset must fit without wrapping the VS trigger into another line.
reg vsync = 0;

// Keep the controls and display stable across the entire frame.
reg [5:0] cursor;
reg [39:0] down;
reg [143:0] grids;
always @(posedge clk) begin
	phase <= phase == 5 ? 3'd0 : phase + 1'b1;
	if (tick) begin
		if (h == 0 && y == 0) begin
			eight_grids <= eight_digits;
			reading <= read_mode;
			cursor <= focus;
			down <= pressed;
			grids <= digits;
		end
		if (h == 211) vsync <= y >= 237 && y < 240;
		if (h == 423) begin
			h <= 0;
			y <= y == 261 ? 9'd0 : y + 1'b1;
		end else h <= h + 1'b1;
	end
end

// Built-in Italian panel for startup and standalone firmware downloads.
// Generate these files with tools/panel_art.py.
reg [9:0] tile_map [0:4479];
reg [5:0] tiles [0:16383];
reg [23:0] palette [0:63];
reg [6:0] segments [0:3*DIGIT_W*DIGIT_H-1];
initial begin
	$readmemh("rtl/panel/map.hex", tile_map);
	$readmemh("rtl/panel/tiles.hex", tiles);
	$readmemh("rtl/panel/palette.hex", palette);
	$readmemh("rtl/panel/segments.hex", segments);
end

// Separate horizontal counters avoid dividing pixel coordinates by 30
// (VFD pitch) or 29 (key pitch). Both run only in their respective spans.
reg [4:0] dx = 0, kx = 0;
reg [3:0] digit = 0, col = 0;
always @(posedge clk) if (tick) begin
	if (h < glass_x || h >= glass_end-1) begin
		dx <= 0;
		digit <= 0;
	end else if (dx == pitch-1) begin
		dx <= 0;
		digit <= digit + 1'b1;
	end else dx <= dx + 1'b1;

	if (h < KEY_X || h >= KEY_END-1) begin
		kx <= 0;
		col <= 0;
	end else if (kx == KEY_W-1) begin
		kx <= 0;
		col <= col + 1'b1;
	end else kx <= kx + 1'b1;
end

wire glass = h >= glass_x && h < glass_end && y >= VFD_Y && y < VFD_Y+{3'd0,DIGIT_H};
wire [5:0] dy = y[5:0] - VFD_Y[5:0];
wire [11:0] stencil_addr = glass ? (eight_grids ? 12'd1200 : reading ? 12'd2400 : 12'd0) + dy*DIGIT_W + {7'd0,dx} : 0;
wire [12:0] tile_addr = active ? y[7:2]*13'd80 + {6'd0,h[8:2]} : 0;

wire external_panel, panel_cap;
wire [23:0] panel_rgb;
wire [16:0] pixel_addr = active ? y*17'd320 + {8'd0,h} : 0;
panel_rom artwork (
	.io_clk(io_clk), .download(panel_download), .clear(panel_clear), .wr(io_wr),
	.addr(io_addr), .data(io_data), .clk(clk), .pixel_addr(pixel_addr),
	.frame_start(tick && h == 0 && y == 0),
	.enabled(external_panel), .cap(panel_cap), .rgb(panel_rgb)
);

wire keypad = h >= KEY_X && h < KEY_END && y >= KEY_Y && y < ROW3+PITCH_Y;
wire [5:0] row_base = y < ROW1 ? 0 : y < ROW2 ? 10 : y < ROW3 ? 20 : 30;
wire [5:0] key = row_base + {2'd0,col};
wire [7:0] row_y = y < ROW1 ? KEY_Y[7:0] : y < ROW2 ? ROW1[7:0] : y < ROW3 ? ROW2[7:0] : ROW3[7:0];
wire [4:0] ky = y[4:0] - row_y[4:0];
wire [4:0] edge_x = kx < KEY_W/2 ? kx : KEY_W-1'b1-kx;
wire [4:0] edge_y = ky < KEY_H/2 ? ky : KEY_H-1'b1-ky;
wire [5:0] corner = {1'b0,edge_x} + {1'b0,edge_y};
wire cap = keypad && (external_panel ||
                      (edge_x >= CAP_INSET && edge_y >= CAP_INSET && corner >= 7));

// Three synchronous ROM reads. Delay CE, sync and blanking together.
reg [4:0] timing1 = 0, timing2 = 0, timing3 = 0;
reg [9:0] tile;
reg [3:0] offset;
reg [5:0] color;
reg [23:0] base;
reg [6:0] stencil;
reg [15:0] bars;
reg glass1, focus1, press1;
reg [2:0] level2, level3;
reg focus2, focus3, press2, press3;
reg lit2, lit3;

always @(posedge clk) begin
	timing1 <= {tick,hb,vb,hsync,vsync};
	tile <= tile_map[tile_addr];
	offset <= {y[1:0],h[1:0]};
	stencil <= segments[stencil_addr];
	// R13 is power-off on Speak & Read. Its tenth position stays dark.
	bars <= digit == 9 ? 16'd0 : grids[16*digit +: 16];
	glass1 <= glass;
	focus1 <= cap && cursor == key;
	press1 <= cap && down[key];

	timing2 <= timing1;
	color <= tiles[{tile,offset}];
	level2 <= glass1 ? stencil[6:4] : 0;
	lit2 <= bars[stencil[3:0]];
	focus2 <= focus1 && (!external_panel || panel_cap);
	press2 <= press1 && (!external_panel || panel_cap);

	timing3 <= timing2;
	base <= external_panel ? panel_rgb : palette[color];
	level3 <= level2;
	lit3 <= lit2;
	focus3 <= focus2;
	press3 <= press2;
end
assign {ce_pix,hblank,vblank,hs,vs} = timing3;

function automatic [23:0] phosphor(input [2:0] level);
	case (level)
		6: phosphor = 24'hb8ffdf;
		5: phosphor = 24'h53ffbd;
		4: phosphor = 24'h2ed69f;
		3: phosphor = 24'h136459;
		2: phosphor = 24'h0d423e;
		default: phosphor = 24'h0a292d;
	endcase
endfunction

// Invert just the selected cap. Preserve the artwork's shape and shading.
wire [23:0] face = focus3 ? ~base : base;
wire [23:0] dim = {1'b0,face[23:17],1'b0,face[15:9],1'b0,face[7:1]};
assign rgb = hblank || vblank ? 24'h000000 :
             lit3 && level3 != 0 ? phosphor(level3) :
             level3 >= 4 ? 24'h10302f :
             press3 ? dim : face;
endmodule
