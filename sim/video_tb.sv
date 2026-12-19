module video_tb;
reg clk = 0;
reg eight_digits = 0, read_mode = 0, spanish = 0;
integer left = 25, stencil_base = 0, pitch = 30;
reg [143:0] digits = {9{16'hffff}};
reg [5:0] focus = 1;
reg [39:0] pressed = 40'b1 << 11;
wire ce, hs, vs, hb, vb;
wire [23:0] rgb;
always #1 clk = ~clk;
reg download = 0, clear = 0, wr = 0;
reg [26:0] addr;
reg [7:0] data;
vfd_video dut (
	.panel_download(download), .panel_clear(clear),
	.io_wr(wr), .io_addr(addr), .io_data(data),
	.clk(clk), .digits(digits), .eight_digits(eight_digits), .read_mode(read_mode), .spanish(spanish),
	.focus(focus), .pressed(pressed),
	.ce_pix(ce), .hs(hs), .vs(vs), .hblank(hb), .vblank(vb), .rgb(rgb)
);

// Fixed interaction coordinates, independent of regenerated artwork and header.
// Check every grid and key before the video pipeline.
integer sx, sy;
always @(posedge clk) if (dut.tick && dut.active) begin
	sx = dut.h;
	sy = dut.y;
	if (dut.glass !== (sx >= left && sx < 320-left && sy >= 33 && sy < 73))
		$fatal(1,"VFD rectangle moved");
	if (dut.glass && (dut.digit !== (sx-left)/pitch ||
	    dut.stencil_addr !== stencil_base + (sy-33)*30 + (sx-left)%pitch))
		$fatal(1,"VFD pitch at %d,%d",sx,sy);
	if (dut.keypad !== (sx >= 15 && sx < 305 && sy >= 99 && sy < 203))
		$fatal(1,"keypad rectangle moved");
	if (dut.keypad && (dut.key !== (sy-99)/26*10 + (sx-15)/29 ||
	    dut.kx !== (sx-15)%29))
		$fatal(1,"key layout at %d,%d",sx,sy);
end

integer clocks = 0;
always @(posedge clk) begin
	clocks = clocks + 1;
	if (ce) begin
		if (clocks != 4) $fatal(1, "pixel interval %d", clocks);
		clocks = 0;
	end
end

integer capture = 0;
string path, panel_path;
reg [7:0] bytes [0:71880];
task load_panel(input string filename);
	integer fd, i;
	begin
		fd = $fopen(filename, "rb");
		if (!fd || $fread(bytes,fd) != 71880) $fatal(1,"bad panel file %s",filename);
		$fclose(fd);
		@(negedge clk);
		download = 1;
		wr = 1;
		for (i = 0; i < 71880; i = i+1) begin
			addr = i;
			data = bytes[i];
			@(negedge clk);
		end
		download = 0;
		wr = 0;
		repeat (3) @(negedge clk);
		if (!dut.artwork.valid) $fatal(1,"panel rejected");
	end
endtask

task frame(input bit expect_panel);
	integer x, y;
	reg [15:0] seen;
	begin
		seen = 0;
		for (y = 0; y < 262; y = y+1)
			for (x = 0; x < 424; x = x+1) begin
				@(posedge clk);
				while (!ce) @(posedge clk);
				if (hb !== (x >= 320) || vb !== (y >= 224) ||
				    hs !== (x >= 344 && x < 376) ||
				    vs !== (y*424+x >= 237*424+212 && y*424+x < 240*424+212))
					$fatal(1,"timing at %d,%d",x,y);
				if (^rgb === 1'bx || ((hb || vb) && rgb !== 0)) $fatal(1,"invalid pixel");
				if (!hb && !vb) begin
					if (capture == 0 && y == 0 && x == 0 && dut.panel_enabled !== expect_panel)
						$fatal(1, "unexpected panel state at frame start");
					if (!dut.panel_enabled && !(y >= 33 && y < 73) && rgb !== 0)
						$fatal(1, "artwork visible without a panel at %d,%d", x, y);
					// Sample the cap interiors without pinning a specific palette.
					if (capture == 0 && expect_panel && y >= 106 && y <= 117 &&
					    x >= 52 && x <= 64 && rgb !== ~dut.base)
						$fatal(1,"Via inversion");
					if (capture == 0 && expect_panel && y == 131 && x == 54 &&
					    rgb !== ((dut.base >> 1) & 24'h7f7f7f))
						$fatal(1,"B press shading");
					if (capture == 0 && y == 132 && x == 25 && rgb !== dut.base)
						$fatal(1,"unselected A");
					if (capture != 0) $fwrite(capture,"%c%c%c",rgb[23:16],rgb[15:8],rgb[7:0]);
					if (pitch == 27 && y >= 33 && y < 73 && x >= 268 && x < 295 && dut.lit3)
						$fatal(1,"Read tenth position lit");
					if (x >= left && x < left+pitch && y >= 33 && y < 73 && dut.lit3 && dut.level3 >= 4) begin
						if (rgb === 0) $fatal(1, "missing VFD pixel");
						seen[dut.segments[stencil_base+(y-33)*30+x-left][3:0]] = 1;
					end
				end
			end
		if (stencil_base == 3600 && (dut.segments[3600 + 13] !== 7'h6e ||
		    dut.segments[3600 + 36*30 + 26] !== 7'h6f))
			$fatal(1, "Spanish accent or decimal point");
		if (capture == 0 && seen !== (pitch == 27 ? 16'h7fff : 16'hffff)) $fatal(1,"missing segments %h",seen);
	end
endtask

// A completed upload must stay hidden until the next frame.
initial begin
	wait (dut.y == 1);
	if (capture == 0) begin
		load_panel("panels/Il Grillo Parlante (1983).pnl");
		if (dut.panel_enabled) $fatal(1, "Grillo panel appeared mid-frame");
		wait (dut.y == 241);
		wait (dut.y == 1);
		eight_digits = 1;
		digits = 0;
		focus = 39;
		pressed = 0;
		wait (dut.y == 150);
		load_panel("panels/Speak & Spell (US 1978).p78");
		if (dut.panel_enabled) $fatal(1, "1978 panel appeared mid-frame");
		wait (dut.y == 241);
		digits = {9{16'hffff}};
		focus = 1;
		pressed = 40'b1 << 11;
		wait (dut.y == 1);
		read_mode = 1;
		eight_digits = 0;
		wait (dut.y == 150);
		load_panel("panels/Speak & Read (1980).rdr");
		wait (dut.y == 241);
		wait (dut.y == 1);
		read_mode = 0;
		eight_digits = 1;
		spanish = 1;
		wait (dut.y == 150);
		load_panel("panels/Speak & Spell (Spanish).pro");
		wait (dut.y == 241);
		wait (dut.y == 150);
		clear = 1;
		repeat (4) @(negedge clk);
		clear = 0;
		if (dut.panel_enabled) $fatal(1, "firmware load retained panel");
	end
end

initial begin
	if ($test$plusargs("read")) begin
		read_mode = 1;
		pitch = 27;
		stencil_base = 2400;
	end
	spanish = $test$plusargs("spanish");
	if ($test$plusargs("english") || $test$plusargs("french") || spanish) begin
		eight_digits = 1;
		left = 40;
		stencil_base = spanish ? 3600 : 1200;
	end
	if ($value$plusargs("rgb=%s",path)) begin
		capture = $fopen(path,"wb");
		if (capture == 0) $fatal(1,"capture open failed");
		if (!$value$plusargs("digits=%h",digits))
			digits = read_mode ? 144'h0000_0000_0000_0000_3070_0039_003f_0038_038f :
			         $test$plusargs("math") ? 144'h00c8_00e7_0000_0000_03c0_003f_0000_0000_0000 :
			         $test$plusargs("french") ? 144'h0000_00f7_0000_00f9_0038_0038_00f9_00f3_00f9 :
			         spanish ? 144'h0000_00f7_00f9_20f3_0301_00f9_0038_00f9_030f :
			         eight_digits ? 144'h0000_00f7_0000_0000_0038_0038_00f9_00f3_00ed :
			                   144'h0000_00f7_0000_0309_1430_0309_20f3_0039_00ed;
		if (!$value$plusargs("focus=%d",focus)) focus = 1;
		if (!$value$plusargs("pressed=%h",pressed)) pressed = 0;
		if ($value$plusargs("panel=%s",panel_path)) begin
			load_panel(panel_path);
			while (!(dut.tick && dut.y == 0 && dut.h == 0)) @(negedge clk);
		end
	end
	if (capture != 0) begin
		frame(1);
		$fclose(capture);
	end else begin
		frame(0); // VFD only
		frame(1); // Grillo
		left = 40;
		stencil_base = 1200;
		frame(1); // 1978
		left = 25;
		pitch = 27;
		stencil_base = 2400;
		frame(1); // Read
		left = 40;
		pitch = 30;
		stencil_base = 3600;
		frame(1); // Spanish
		$display("PASS 320x224 panels, 8/9/10 positions, Read stress marks and dark tenth cell, inverted cursor");
	end
	$finish;
end
endmodule
