module firmware_tb;
reg clk = 0, reset = 1, download = 0, wr = 0;
reg cart_download = 0;
reg [2:0] machine;
reg [10:0] ps2 = 0;
reg [7:0] pad = 0;
wire [5:0] focus;
reg [26:0] addr = 0;
reg [7:0] data;
wire [143:0] digits;
wire powered, eight_digits, read_mode;
bit english, french, reading, math, math84;
integer size;
reg patent_filter = 0, selected = 0;
wire signed [15:0] audio;
always #1 clk = ~clk;
grillo dut (
	.clk(clk), .reset(reset), .pad(pad), .ps2_key(ps2),
	.focus(focus), .pressed(), .powered(powered),
	.eight_digits(eight_digits), .read_mode(read_mode), .digits(digits),
	.machine(machine), .patent_filter(patent_filter), .audio(audio),
	.cart_download(cart_download), .download(download),
	.wr(wr), .addr(addr), .data(data)
);
integer fd, pcm, patent_pcm, i;
string path;
reg [7:0] image [0:39295];
integer samples = 0;
integer transfers = 0;
integer voice = 0;
always @(posedge clk) begin
	if (dut.m0) transfers = transfers + 1;
	if (dut.ce_sample) begin
		// Check the filter selected at the previous sample boundary.
		if (audio !== (selected ? dut.patent_pcm : dut.pcm))
			$fatal(1, "filter switch at sample %d", samples);
		selected <= patent_filter;
		if (pcm != 0) $fwrite(pcm, "%c%c", dut.pcm[7:0], dut.pcm[15:8]);
		if (patent_pcm != 0) $fwrite(patent_pcm, "%c%c", dut.patent_pcm[7:0], dut.patent_pcm[15:8]);
		if (audio > 128 || audio < -128) voice = voice + 1;
		if ($test$plusargs("trace") && samples % 800 == 0) begin
			$display("sample %d %h R=%h pc=%h op=%h x=%h y=%h a=%h bits=%d voiced=%d", samples, digits, dut.r, {dut.cpu.pa, dut.cpu.pc}, dut.cpu.op, dut.cpu.x, dut.cpu.y, dut.cpu.a, transfers, voice);
			$fflush();
		end
		samples = samples + 1;
	end
end

// R8 is disconnected on the eight-digit display.
wire [143:0] visible = {(english || french) ? 16'd0 : digits[143:128], digits[127:0]};
wire [143:0] prompt = reading ? 144'h0000_0000_0000_0000_0000_0000_00f3_00f7_1409 :
                       math ? 144'h000f_0000_0039_00c8_0000_0000_03c0_0000_0000 :
                       french ? 144'h0000_00f7_0000_00f9_0038_0038_00f9_00f3_00f9 :
                       english ? 144'h0000_00f7_0000_0000_0038_0038_00f9_00f3_00ed :
                           144'h0000_00f7_0000_0309_1430_0309_20f3_0039_00ed;
task load;
	begin
		download = 1;
		repeat (3) @(negedge clk);
		for (i = 0; i < size; i = i+1) begin
			wr = 1;
			addr = i[26:0];
			data = image[i];
			@(negedge clk);
			wr = 0;
			@(negedge clk);
		end
		download = 0;
		repeat (3) @(negedge clk);
		if (!dut.run || dut.tmc0281 !== english || dut.math_mode !== math ||
		    read_mode !== reading || eight_digits !== (english || french))
			$fatal(1, "Machine configuration at boot");
		if (digits !== 0) $fatal(1, "Loader status persisted after boot");
	end
endtask

task select_key(input [5:0] expected);
	begin
		if (focus !== expected) $fatal(1, "pad focus %d, expected %d", focus, expected);
		pad = 8'h10;
		repeat (2000000) @(negedge clk);
		pad = 0;
		repeat (2000000) @(negedge clk);
	end
endtask

task press(input [8:0] code);
	begin
		ps2 = {~ps2[10], 1'b1, code};
		// Read scans Off slowly during Word Zap. Hold through a complete scan.
		repeat (reading ? 5000000 : 2000000) @(negedge clk);
		ps2 = {~ps2[10], 1'b0, code};
		repeat (2000000) @(negedge clk);
	end
endtask

initial begin
	if (!$value$plusargs("image=%s", path)) $fatal(1, "expected +image=...");
	english = $test$plusargs("english");
	french = $test$plusargs("french");
	reading = $test$plusargs("snread");
	math84 = $test$plusargs("snmatha");
	math = math84 || $test$plusargs("snmath");
	machine = math ? 3'd4 : reading ? 3'd3 : english ? 3'd2 : french ? 3'd1 : 3'd0;
	size = (english || math || reading) ? 39296 : 22912;
	fd = $fopen(path, "rb");
	if (fd == 0 || $fread(image, fd) != size) $fatal(1, "bad image");
	$fclose(fd);
	if ($value$plusargs("pcm=%s", path)) pcm = $fopen(path, "wb");
	if ($value$plusargs("patent_pcm=%s", path)) patent_pcm = $fopen(path, "wb");
	repeat (8) @(negedge clk);
	reset = 0;
	load();
	// A pending OSD choice must not affect playback, wake or OSD reset.
	machine = math ? 3'd0 : 3'd4;
	while (samples < 4000) @(negedge clk);
	patent_filter = 1;
	if (dut.use_patent) $fatal(1, "unexpected initial filter");
	while (samples < 12000) @(negedge clk);
	if (visible !== prompt || voice < 4000) $fatal(1, "boot prompt or startup speech %h", visible);
	if (math) begin
		// Slot 2 must have no effect on a machine without a cartridge connector.
		cart_download = 1;
		repeat (8) @(negedge clk);
		if (!dut.run || visible !== prompt || dut.load_cart)
			$fatal(1, "Module transfer interrupted Math");
		cart_download = 0;
	end else if (!reading) select_key(1);
	while (samples < 16000) @(negedge clk);
	patent_filter = 0;
	if (!dut.use_patent) $fatal(1, "patent filter wasn't selected");
	if (math || reading) begin
		// The longer introductions ignore Go at the spelling units' 1.5 s mark.
		while (samples < 32800) @(negedge clk);
		select_key(math ? 29 : 1);
		while (samples < 64000) @(negedge clk);
	end else while (samples < 49000) @(negedge clk);
	if (voice < 10000 || transfers < 1000) $fatal(1, "missing speech after Go");
	if (pcm != 0) $fclose(pcm);
	if (patent_pcm != 0) $fclose(patent_pcm);
	pcm = 0;
	patent_pcm = 0;
	if (math || reading) begin
		// First exercise from the matching MAME run, including the Read word BLOCK.
		if (visible !== (reading ? 144'h0000_0000_0000_0000_3070_0039_003f_0038_038f :
		                 math84 ? 144'h00c8_0007_0000_0000_03c0_00cf_0000_0000_0000 :
		                 144'h00c8_00e7_0000_0000_03c0_003f_0000_0000_0000))
			$fatal(1, "unexpected first exercise %h", visible);
		if (math) while (samples < 80000) @(negedge clk);
	end else begin
		pad = 8'h04; // Down from Via to B
		repeat (4) @(negedge clk);
		pad = 0;
		repeat (4) @(negedge clk);
		select_key(11);
		while (samples < 57000) @(negedge clk);
		if (digits[15:0] !== 16'h038f) $fatal(1, "dictation input %h", digits);
	end
	press(9'h006); // Stop
	if (powered || digits !== 0 || audio !== 0) $fatal(1, "Off power=%b display=%h audio=%d", powered, digits, audio);
	select_key(9); // Power on
	if (reading) repeat (20000000) @(negedge clk);
	if (!powered || visible !== prompt) $fatal(1, "power on %h", digits);
	reset = 1;
	repeat (8) @(negedge clk);
	reset = 0;
	repeat (reading ? 24000000 : 4000000) @(negedge clk);
	if (visible !== prompt) $fatal(1, "OSD reset");
	$display("PASS machine selection, boot, start, both filters, PS/2 power off, pad wake and reset");
	$finish;
end
initial #850000000 $fatal(1, "firmware timeout");
endmodule
