module video_tb;
reg clk = 0, scandouble = 0;
reg [143:0] digits = {9{16'hffff}};
reg [5:0] focus = 1;
reg [39:0] pressed = 40'b1 << 11;
wire ce, hs, vs, de;
wire [23:0] rgb;
always #1 clk = ~clk;
vfd_video dut (
	.clk(clk), .scandouble(scandouble), .digits(digits),
	.focus(focus), .pressed(pressed),
	.ce_pix(ce), .hs(hs), .vs(vs), .de(de), .rgb(rgb)
);

// Fixed interaction coordinates, independent of regenerated artwork and header.
// Check every grid and key in both scanning modes before the three ROM stages.
integer sx, sy;
always @(posedge clk) if (dut.tick && dut.active) begin
	sx = dut.h;
	sy = dut.y;
	if (dut.CAP_INSET != 2) $fatal(1,"key inset changed");
	if (dut.glass !== (sx >= 25 && sx < 295 && sy >= 33 && sy < 73))
		$fatal(1,"VFD rectangle moved");
	if (dut.glass && (dut.digit !== (sx-25)/30 ||
	    dut.stencil_addr !== (sy-33)*30 + (sx-25)%30))
		$fatal(1,"VFD pitch at %d,%d",sx,sy);
	if (dut.keypad !== (sx >= 15 && sx < 305 && sy >= 99 && sy < 203))
		$fatal(1,"keypad rectangle moved");
	if (dut.keypad && (dut.key !== (sy-99)/26*10 + (sx-15)/29 ||
	    dut.kx !== (sx-15)%29 || dut.ky !== (sy-99)%26))
		$fatal(1,"key layout at %d,%d",sx,sy);
end

integer capture = 0;
string path;
reg [23:0] pixels [0:76799];
task frame(input integer scale);
	integer x, y, pos;
	reg [15:0] seen;
	begin
		seen = 0;
		for (y = 0; y < 262*scale; y = y+1)
			for (x = 0; x < 424; x = x+1) begin
				@(posedge clk);
				while (!ce) @(posedge clk);
				if (de !== (x < 320 && y < 240*scale) ||
				    hs !== (x >= 344 && x < 376) ||
				    vs !== (y >= 245*scale && y < 248*scale))
					$fatal(1,"timing at %d,%d",x,y);
				if (^rgb === 1'bx || (!de && rgb !== 0)) $fatal(1,"invalid pixel");
				if (de) begin
					pos = y/scale*320+x;
					// Sample the cap interiors without pinning a specific palette.
					if (capture == 0 && y/scale >= 105 && y/scale <= 119 &&
					    x >= 50 && x <= 66 && rgb !== ~dut.base)
						$fatal(1,"Via inversion");
					if (capture == 0 && y/scale == 131 && x == 54 &&
					    rgb !== ((dut.base >> 1) & 24'h7f7f7f))
						$fatal(1,"B press shading");
					if (capture == 0 && y/scale == 132 && x == 25 && rgb !== dut.base)
						$fatal(1,"unselected A");
					if (capture != 0) $fwrite(capture,"%c%c%c",rgb[23:16],rgb[15:8],rgb[7:0]);
					if (scale == 1) pixels[pos] = rgb;
					else if (pixels[pos] !== rgb) $fatal(1,"line doubling at %d,%d",x,y);
					if (x >= 25 && x < 55 && y/scale >= 33 && y/scale < 73 && dut.lit3 && dut.level3 >= 4)
						seen[dut.segments[(y/scale-33)*30+x-25][3:0]] = 1;
				end
			end
		if (capture == 0 && seen !== 16'hffff) $fatal(1,"missing segments %h",seen);
	end
endtask

// Switch exactly at the input frame boundary. Three pipeline clocks
// still carry the last native pixel when the next frame starts.
initial begin
	wait (dut.v == 261 && dut.h == 423);
	wait (dut.v == 0);
	scandouble = 1;
end

// Changes during active video must wait for the next frame.
initial begin
	wait (dut.v == 1);
	if (capture == 0) begin
		digits = 0;
		focus = 39;
		pressed = 0;
		wait (dut.v == 241);
		digits = {9{16'hffff}};
		focus = 1;
		pressed = 40'b1 << 11;
	end
end

initial begin
	if ($value$plusargs("rgb=%s",path)) begin
		capture = $fopen(path,"wb");
		if (capture == 0) $fatal(1,"capture open failed");
		if (!$value$plusargs("digits=%h",digits))
			digits = 144'h0000_00f7_0000_0309_1430_0309_20f3_0039_00ed;
		if (!$value$plusargs("focus=%d",focus)) focus = 1;
		if (!$value$plusargs("pressed=%h",pressed)) pressed = 0;
	end
	frame(1);
	if (capture != 0) $fclose(capture);
	else begin
		if (pixels[220*320+34] !== 24'hffec55) $fatal(1,"Via caption");
		frame(2);
		$display("PASS 320x240 panel, fixed 9 grids and 40 keys, inverted cursor, line doubling and all 16 segments");
	end
	$finish;
end
endmodule
