// Exercise the complete post-render pipeline, including the template mixer.
module mixer_tb;
reg clk = 0, doubled = 0;
reg [3:0] hoffset = 0, voffset = 0;
wire [21:0] gamma_bus;
assign gamma_bus[20:0] = {clk,20'b0};
wire ce, de, hs, vs;
wire [23:0] rgb;
always #1 clk = ~clk;
reg download = 0;
reg [26:0] addr = 0;
reg [7:0] data = 0;
reg [7:0] panel [0:71879];
grillo_video dut (
	.panel_download(download), .panel_clear(1'b0),
	.io_wr(download), .io_addr(addr), .io_data(data),
	.eight_digits(1'b0), .read_mode(1'b0), .spanish(1'b0),
	.clk(clk), .scandouble(doubled), .hoffset(hoffset), .voffset(voffset),
	.digits(144'h0000_00f7_0000_0309_1430_0309_20f3_0039_00ed),
	.focus(6'd1), .pressed(40'd0), .gamma_bus(gamma_bus),
	.video_clk(), .sl(), .ce_pix(ce), .hs(hs), .vs(vs), .de(de), .rgb(rgb)
);

reg [23:0] reference [0:320*224-1];
integer input_pos = 0;
always @(posedge clk) if (dut.ce && !dut.hb && !dut.vb) begin
	reference[input_pos] = dut.pixels;
	input_pos = (input_pos + 1) % (320*224);
end

reg old_de, old_hs, old_vs;
integer hzero, vzero;
task automatic measure(input integer dx, dy, scale);
	integer i, x, lines, pulses, hs_pos, vs_pos, mismatches;
	begin
		hoffset = dx[3:0];
		voffset = dy[3:0];
		doubled = scale == 2;
		// Allow two fields for JTFRAME's pulse measurements and polarity detection.
		repeat (4*424*262*4) @(posedge clk);
		@(posedge vs);
		@(posedge de);
		x = 0;
		lines = 0;
		pulses = 0;
		hs_pos = -1;
		vs_pos = -1;
		mismatches = 0;
		old_hs = 0;
		old_vs = 0;
		old_de = 0;
		for (i = 0; i < 424*262*scale; i = i+1) begin
			@(negedge clk);
			while (!ce) @(negedge clk);
			if (hs && !old_hs) begin
				if (hs_pos == -1) hs_pos = i;
				if (i != hs_pos + 424*pulses) $fatal(1,"line length at %d",i);
				pulses = pulses + 1;
			end
			if (vs && !old_vs) vs_pos = i;
			if (de) begin
				if (hs || vs) $fatal(1,"sync during active video");
				if (rgb !== reference[(lines/scale)*320+x]) begin
					if (mismatches == 0) $display("first RGB mismatch %d,%d %h vs %h",x,lines,rgb,reference[(lines/scale)*320+x]);
					mismatches = mismatches + 1;
				end
				x = x + 1;
			end else if (old_de) begin
				if (x != 320) $fatal(1,"line %d width %d",lines,x);
				lines = lines + 1;
				x = 0;
			end
			old_de = de;
			old_hs = hs;
			old_vs = vs;
		end
		$display("scale=%0d H=%0d V=%0d lines=%0d pulses=%0d hs=%0d vs=%0d mismatches=%0d",
		         scale,dx,dy,lines,pulses,hs_pos,vs_pos,mismatches);
		if (lines != 224*scale || pulses != 262*scale || vs_pos < 0) $fatal(1,"frame size");
		if (dx == 0 && dy == 0) begin
			hzero = hs_pos;
			vzero = vs_pos;
		end else if (hs_pos != hzero+2*dx || vs_pos != vzero+2*dx+424*dy*scale)
			$fatal(1,"offset");
		if (mismatches != 0) $fatal(1,"RGB");
	end
endtask
initial begin
	integer fd, i;
	fd = $fopen("panels/Il Grillo Parlante (1983).pnl", "rb");
	if (!fd || $fread(panel, fd) != 71880) $fatal(1, "bad Grillo panel");
	$fclose(fd);
	for (i = 0; i < 71880; i = i+1) begin
		@(negedge clk);
		download = 1;
		addr = i[26:0];
		data = panel[i];
	end
	@(negedge clk);
	download = 0;
	wait (dut.panel.panel_enabled);
	measure(0,0,1);
	measure(-8,7,1);
	measure(7,-8,1);
	measure(0,0,2);
	measure(-8,7,2);
	measure(7,-8,2);
	$display("PASS MiSTer mixer, CRT offsets and line doubling");
	$finish;
end
initial #100000000 $fatal(1,"mixer timeout");
endmodule
