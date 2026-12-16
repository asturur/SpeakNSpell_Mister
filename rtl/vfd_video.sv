// 320 x 224 at (80/3 MHz) / (4 * 424 * 262) = 60.01 Hz.
// The MiSTer video mixer handles forced line doubling.
module vfd_video (
	input          clk,
	input  [143:0] digits,
	input          eight_digits, read_mode, spanish,
	input          panel_download, panel_clear, io_wr,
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
reg eight_grids = 0, reading = 0, accent = 0;
// All stencils have a 30-pixel stride. Read uses 27 columns per position.
wire [4:0] pitch = reading ? READ_DIGIT_W : DIGIT_W;
wire [8:0] glass_x = eight_grids ? US_VFD_X : VFD_X;
wire [8:0] glass_end = eight_grids ? US_VFD_X + 9'd8*DIGIT_W : VFD_X + 9'd9*DIGIT_W;
localparam [8:0] KEY_END = KEY_X + 9'd10*KEY_W;
localparam [8:0] PITCH_Y = {4'd0, KEY_H};
localparam [8:0] ROW1 = KEY_Y + PITCH_Y, ROW2 = ROW1 + PITCH_Y, ROW3 = ROW2 + PITCH_Y;

reg [1:0] phase = 0;
reg [8:0] h = 0, y = 0;
wire tick = phase == 0;
wire hb = h >= 320;
wire vb = y >= 224;
wire active = !hb && !vb;
wire hsync = h >= 344 && h < 376;
// Transition VS inside the line, before HS. Both signs of the JTFRAME
// horizontal offset must fit without wrapping the VS trigger into another line.
reg vsync = 0;

// Latch controls and display once per frame.
reg [5:0] cursor;
reg [39:0] down;
reg [143:0] grids;
always @(posedge clk) begin
	phase <= phase + 1'b1;
	if (tick) begin
		if (h == 0 && y == 0) begin
			eight_grids <= eight_digits;
			reading <= read_mode;
			accent <= spanish;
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

// Each stencil entry selects a segment and its phosphor intensity.
reg [6:0] segments [0:4*DIGIT_W*DIGIT_H-1];
initial $readmemh("rtl/panel/segments.hex", segments);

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

wire glass = h >= glass_x && h < glass_end && y >= VFD_Y && y < VFD_Y+{3'd0, DIGIT_H};
wire [5:0] dy = y[5:0] - VFD_Y[5:0];
wire [12:0] stencil_base = accent ? 13'd3600 : reading ? 13'd2400 : eight_grids ? 13'd1200 : 13'd0;
wire [12:0] stencil_addr = glass ? stencil_base + dy*DIGIT_W + {8'd0, dx} : 0;

wire panel_enabled, panel_cap;
wire [23:0] panel_rgb;
wire [16:0] pixel_addr = active ? y*17'd320 + {8'd0, h} : 0;
panel_rom artwork(
    .download    ( panel_download           ),
    .clear       ( panel_clear              ),
    .wr          ( io_wr                    ),
    .addr        ( io_addr                  ),
    .data        ( io_data                  ),
    .clk         ( clk                      ),
    .pixel_addr  ( pixel_addr               ),
    .frame_start ( tick && h == 0 && y == 0 ),
    .enabled     ( panel_enabled            ),
    .cap         ( panel_cap                ),
    .rgb         ( panel_rgb                )
);

wire keypad = h >= KEY_X && h < KEY_END && y >= KEY_Y && y < ROW3+PITCH_Y;
wire [5:0] row_base = y < ROW1 ? 0 : y < ROW2 ? 10 : y < ROW3 ? 20 : 30;
wire [5:0] key = row_base + {2'd0, col};

// Align the key mask, palette lookup and VFD with the three-cycle video delay.
reg [4:0] timing1 = 0, timing2 = 0, timing3 = 0;
reg [23:0] base;
reg [6:0] stencil;
reg [15:0] bars;
reg glass1, focus1, press1;
reg [2:0] level2, level3;
reg focus2, focus3, press2, press3;
reg lit2, lit3;

always @(posedge clk) begin
	timing1 <= {tick, hb, vb, hsync, vsync};
	stencil <= segments[stencil_addr];
	// R13 is power-off on Speak & Read. Its tenth position stays dark.
	bars <= digit == 9 ? 16'd0 : grids[16*digit +: 16];
	glass1 <= glass;
	focus1 <= keypad && cursor == key;
	press1 <= keypad && down[key];

	timing2 <= timing1;
	level2 <= glass1 ? stencil[6:4] : 0;
	lit2 <= bars[stencil[3:0]];
	focus2 <= focus1 && panel_cap;
	press2 <= press1 && panel_cap;

	timing3 <= timing2;
	base <= panel_enabled ? panel_rgb : 24'd0;
	level3 <= level2;
	lit3 <= lit2;
	focus3 <= panel_enabled && focus2;
	press3 <= panel_enabled && press2;
end
assign {ce_pix, hblank, vblank, hs, vs} = timing3;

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

// The key mask limits inversion to the selected cap.
wire [23:0] face = focus3 ? ~base : base;
wire [23:0] dim = {1'b0, face[23:17], 1'b0, face[15:9], 1'b0, face[7:1]};
assign rgb = hblank || vblank ? 24'h000000 :
             lit3 && level3 != 0 ? phosphor(level3) :
             level3 >= 4 ? 24'h10302f :
             press3 ? dim : face;
endmodule
