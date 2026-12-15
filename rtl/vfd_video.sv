// 320 x 240 at 20 MHz / (3 * 424 * 262) = 60.01 Hz. In forced
// scandoubler mode emit two pixels per three clocks and repeat each line.
module vfd_video (
	input          clk,
	input          scandouble,
	input  [143:0] digits,
	input    [5:0] focus,
	input   [39:0] pressed,
	output         ce_pix,
	output         hs,
	output         vs,
	output         de,
	output  [23:0] rgb
);

`include "rtl/panel/layout.svh"
localparam [8:0] VFD_END = VFD_X + 9'd9*DIGIT_W;
localparam [8:0] KEY_END = KEY_X + 9'd10*KEY_W;
localparam [8:0] PITCH_Y = {4'd0,KEY_H};
localparam [8:0] ROW1 = KEY_Y + PITCH_Y, ROW2 = ROW1 + PITCH_Y, ROW3 = ROW2 + PITCH_Y;

reg [1:0] phase = 0;
reg [8:0] h = 0;
reg [9:0] v = 0;
wire tick = (phase == 0) || (scandouble && phase == 2);
wire [8:0] y = scandouble ? v[9:1] : v[8:0];
wire active = h < 320 && y < 240;
wire hsync = h >= 344 && h < 376;
wire vsync = y >= 245 && y < 248;

// Keep the controls and display stable across the entire frame.
reg [5:0] cursor;
reg [39:0] down;
reg [143:0] grids;
always @(posedge clk) begin
	phase <= phase == 2 ? 0 : phase + 1'b1;
	if (tick) begin
		if (h == 0 && v == 0) begin
			cursor <= focus;
			down <= pressed;
			grids <= digits;
		end
		if (h == 423) begin
			h <= 0;
			v <= v >= (scandouble ? 523 : 261) ? 0 : v + 1'b1;
		end else h <= h + 1'b1;
	end
end

// The background is a 4x4 tile map. No frame buffer or external RAM.
// Generate these files with tools/panel_art.py.
reg [9:0] tile_map [0:4799];
reg [5:0] tiles [0:16383];
reg [23:0] palette [0:63];
reg [55:0] captions [0:319];
reg [6:0] segments [0:DIGIT_W*DIGIT_H-1];
initial begin
	$readmemh("rtl/panel/map.hex", tile_map);
	$readmemh("rtl/panel/tiles.hex", tiles);
	$readmemh("rtl/panel/palette.hex", palette);
	$readmemh("rtl/panel/captions.hex", captions);
	$readmemh("rtl/panel/segments.hex", segments);
end

// Separate horizontal counters avoid dividing pixel coordinates by 30
// (VFD pitch) or 29 (key pitch). Both run only in their respective spans.
reg [4:0] dx = 0, kx = 0;
reg [3:0] digit = 0, col = 0;
always @(posedge clk) if (tick) begin
	if (h < VFD_X || h >= VFD_END-1) begin
		dx <= 0;
		digit <= 0;
	end else if (dx == DIGIT_W-1) begin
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

wire glass = h >= VFD_X && h < VFD_END && y >= VFD_Y && y < VFD_Y+{3'd0,DIGIT_H};
wire [5:0] dy = y[5:0] - VFD_Y[5:0];
wire [10:0] stencil_addr = glass ? dy*DIGIT_W + {6'd0,dx} : 0;
wire [12:0] tile_addr = active ? y[7:2]*13'd80 + {6'd0,h[8:2]} : 0;
wire [5:0] caption_x = h[5:0] - 6'd34;
wire caption_area = h >= 34 && h < 90 && y >= 220 && y < 227;
wire [2:0] caption_y = y[2:0] - 3'd4;

wire keypad = h >= KEY_X && h < KEY_END && y >= KEY_Y && y < ROW3+PITCH_Y;
wire [5:0] row_base = y < ROW1 ? 0 : y < ROW2 ? 10 : y < ROW3 ? 20 : 30;
wire [5:0] key = row_base + {2'd0,col};
wire [7:0] row_y = y < ROW1 ? KEY_Y[7:0] : y < ROW2 ? ROW1[7:0] : y < ROW3 ? ROW2[7:0] : ROW3[7:0];
wire [4:0] ky = y[4:0] - row_y[4:0];
wire [4:0] edge_x = kx < KEY_W/2 ? kx : KEY_W-1'b1-kx;
wire [4:0] edge_y = ky < KEY_H/2 ? ky : KEY_H-1'b1-ky;
wire [5:0] corner = {1'b0,edge_x} + {1'b0,edge_y};
wire cap = keypad && edge_x >= CAP_INSET && edge_y >= CAP_INSET && corner >= 7;

// Three synchronous ROM reads. Delay CE, sync and blanking by the same
// amount, even when two adjacent clocks both carry a valid pixel.
reg [3:0] timing1 = 0, timing2 = 0, timing3 = 0;
reg [9:0] tile;
reg [3:0] offset;
reg [5:0] color;
reg [23:0] base;
reg [6:0] stencil;
reg [15:0] bars;
reg [55:0] caption;
reg [5:0] letter_x;
reg glass1, caption1, focus1, press1;
reg [2:0] level2, level3;
reg caption2, caption3, focus2, focus3, press2, press3;
reg lit2, lit3;

always @(posedge clk) begin
	timing1 <= {tick,active,hsync,vsync};
	tile <= tile_map[tile_addr];
	offset <= {y[1:0],h[1:0]};
	stencil <= segments[stencil_addr];
	bars <= grids[16*digit +: 16];
	glass1 <= glass;
	caption <= captions[{cursor,caption_y}];
	letter_x <= caption_area ? caption_x : 0;
	caption1 <= caption_area;
	focus1 <= cap && cursor == key;
	press1 <= cap && down[key];

	timing2 <= timing1;
	color <= tiles[{tile,offset}];
	level2 <= glass1 ? stencil[6:4] : 0;
	lit2 <= bars[stencil[3:0]];
	caption2 <= caption1 && caption[letter_x];
	focus2 <= focus1;
	press2 <= press1;

	timing3 <= timing2;
	base <= palette[color];
	level3 <= level2;
	lit3 <= lit2;
	caption3 <= caption2;
	focus3 <= focus2;
	press3 <= press2;
end
assign {ce_pix,de,hs,vs} = timing3;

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
assign rgb = !de ? 24'h000000 :
             lit3 && level3 != 0 ? phosphor(level3) :
             level3 >= 4 ? 24'h10302f :
             caption3 ? 24'hffec55 :
             press3 ? dim : face;
endmodule
