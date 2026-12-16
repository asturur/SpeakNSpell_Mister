// Feed the 40 MHz MiSTer video chain one native pixel every six clocks.
// JTFRAME moves only the sync pulses. Blanking, RGB and key coordinates
// stay aligned even when the analog display position changes.
module grillo_video (
	input          clk,
	input          scandouble,
	input    [3:0] hoffset, voffset,
	input  [143:0] digits,
	input          eight_digits, read_mode,
	input          io_clk, panel_download, panel_clear, io_wr,
	input   [26:0] io_addr,
	input    [7:0] io_data,
	input    [5:0] focus,
	input   [39:0] pressed,
	inout   [21:0] gamma_bus,
	output         video_clk, ce_pix, hs, vs, de,
	output   [1:0] sl,
	output  [23:0] rgb
);

wire ce, hb, vb, raw_hs, raw_vs, shifted_hs, shifted_vs;
wire [23:0] pixels;
vfd_video panel(
    .io_clk         ( io_clk         ),
    .panel_download ( panel_download ),
    .panel_clear    ( panel_clear    ),
    .io_wr          ( io_wr          ),
    .io_addr        ( io_addr        ),
    .io_data        ( io_data        ),
    .clk            ( clk            ),
    .eight_digits   ( eight_digits   ),
    .read_mode      ( read_mode      ),
    .digits         ( digits         ),
    .focus          ( focus          ),
    .pressed        ( pressed        ),
    .ce_pix         ( ce             ),
    .hs             ( raw_hs         ),
    .vs             ( raw_vs         ),
    .hblank         ( hb             ),
    .vblank         ( vb             ),
    .rgb            ( pixels         )
);

// Apply OSD changes in blanking so they cannot split a sync pulse.
reg [3:0] x_shift = 0, y_shift = 0;
reg last_vb = 0;
always @(posedge clk) if (ce) begin
	last_vb <= vb;
	if (vb && !last_vb) begin
		x_shift <= hoffset;
		y_shift <= voffset;
	end
end

jtframe_resync position(
    .clk     ( clk        ),
    .pxl_cen ( ce         ),
    .hs_in   ( raw_hs     ),
    .vs_in   ( raw_vs     ),
    .LHBL    ( !hb        ),
    .LVBL    ( !vb        ),
    .hoffset ( x_shift    ),
    .voffset ( y_shift    ),
    .hs_out  ( shifted_hs ),
    .vs_out  ( shifted_vs )
);

arcade_video #(
    .WIDTH ( 320 ),
    .DW    ( 24  )
) mixer(
    .clk_video          ( clk        ),
    .ce_pix             ( ce         ),
    .RGB_in             ( pixels     ),
    .HBlank             ( hb         ),
    .VBlank             ( vb         ),
    .HSync              ( shifted_hs ),
    .VSync              ( shifted_vs ),
    .forced_scandoubler ( scandouble ),
    .fx                 ( 3'd0       ),
    .gamma_bus          ( gamma_bus  ),
    .CLK_VIDEO          ( video_clk  ),
    .CE_PIXEL           ( ce_pix     ),
    .VGA_R              ( rgb[23:16] ),
    .VGA_G              ( rgb[15:8]  ),
    .VGA_B              ( rgb[7:0]   ),
    .VGA_HS             ( hs         ),
    .VGA_VS             ( vs         ),
    .VGA_DE             ( de         ),
    .VGA_SL             ( sl         )
);
endmodule
