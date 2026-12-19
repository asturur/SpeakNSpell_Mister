module firmware_tb;
import tms51xx_pkg::*;
chip_t expected_chip;
reg clk = 0, reset = 1, download = 0, wr = 0;
reg cart_download = 0;
wire panel_download, panel_enabled;
wire [26:0] panel_addr;
reg [10:0] ps2 = 0;
reg [7:0] pad = 0;
wire [5:0] focus;
reg [26:0] addr = 0;
reg [7:0] data;
wire [143:0] digits;
wire powered, eight_digits, read_mode, spanish_mode;
bit english, spanish, french, reading, math, math84, math_patent, us81, uk81;
string model;
integer size;
wire signed [15:0] audio;
always #1 clk = ~clk;
grillo dut (
	.clk(clk), .reset(reset), .pad(pad), .ps2_key(ps2),
	.focus(focus), .pressed(), .powered(powered),
	.eight_digits(eight_digits), .read_mode(read_mode), .spanish(spanish_mode), .digits(digits),
	.panel_download(panel_download), .panel_addr(panel_addr), .audio(audio),
	.cart_download(cart_download), .download(download),
	.wr(wr), .addr(addr), .data(data)
);

panel_rom panel (
	.clk(clk), .download(panel_download), .clear(download && !panel_download),
	.wr(wr), .addr(panel_addr), .data(data), .frame_start(1'b1),
	.pixel_addr(17'd0), .enabled(panel_enabled), .cap(), .rgb()
);

integer fd, pcm, i;
string path;
reg [7:0] image [0:111192];
integer samples = 0;
integer transfers = 0;
integer voice = 0;
integer frames = 0;
always @(posedge clk) begin
	if (dut.run && dut.r[12] && dut.r[11] && |dut.ctl_oe)
		$fatal(1, "CTL contention at sample %0d, R=%h", samples, dut.r);
	if (dut.rom_fall && dut.m0) transfers = transfers + 1;
	if (dut.ce_sample) begin
		if (pcm != 0) $fwrite(pcm, "%c%c", audio[7:0], audio[15:8]);
		if (dut.speech.active && dut.speech.ip == 0 && dut.speech.pc == 0 &&
		    !dut.speech.write_cycle) frames = frames + 1;
		if (audio > 128 || audio < -128) voice = voice + 1;
		if ($test$plusargs("trace") && samples % 800 == 0) begin
			$display("sample %d %h R=%h pc=%h op=%h x=%h y=%h a=%h bits=%d voiced=%d", samples, digits, dut.r, {dut.cpu.pa, dut.cpu.pc}, dut.cpu.op, dut.cpu.x, dut.cpu.y, dut.cpu.a, transfers, voice);
			$fflush();
		end
		samples = samples + 1;
	end
end

// R8 is disconnected on the eight-digit display.
wire [143:0] visible = {(english || spanish || french) ? 16'd0 : digits[143:128], digits[127:0]};
wire [143:0] prompt = reading ? 144'h0000_0000_0000_0000_0000_0000_00f3_00f7_1409 :
                       math ? 144'h000f_0000_0039_00c8_0000_0000_03c0_0000_0000 :
                       spanish ? 144'h0000_00f7_00f9_20f3_0301_00f9_0038_00f9_030f :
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
		if (!dut.run || !panel_enabled || dut.speech.chip !== expected_chip ||
		    dut.two_banks !== (size == 111192) || dut.math_mode !== math ||
		    spanish_mode !== spanish || read_mode !== reading || eight_digits !== (english || spanish || french))
			$fatal(1, "Machine configuration at boot");
		if (digits !== 0) $fatal(1, "Loader status persisted after boot");
	end
endtask

// The common PLL supplies 80,000 clocks every three milliseconds.
function automatic integer clocks_ms(input integer ms);
	clocks_ms = (80000 * ms + 1) / 3;
endfunction

task select_key(input [5:0] expected);
	begin
		if (focus !== expected) $fatal(1, "pad focus %d, expected %d", focus, expected);
		pad = 8'h10;
		repeat (clocks_ms(100)) @(negedge clk);
		pad = 0;
		repeat (clocks_ms(100)) @(negedge clk);
	end
endtask

task press(input [8:0] code);
	begin
		ps2 = {~ps2[10], 1'b1, code};
		// Read scans Off slowly during Word Zap. Hold through a complete scan.
		repeat (clocks_ms(reading ? 250 : 100)) @(negedge clk);
		ps2 = {~ps2[10], 1'b0, code};
		repeat (clocks_ms(100)) @(negedge clk);
	end
endtask

// The Italian game chooses its word list from the timing of VIA.
// Check the serial ROM address at SPEAK so a different list fails the recording.
task expect_speech(input [17:0] address);
	begin
		while (!dut.speech.speak) @(negedge clk);
		if (dut.voice_memory.vsm.address !== address)
			$fatal(1, "expected speech at %h, got %h", address, dut.voice_memory.vsm.address);
		@(negedge clk);
	end
endtask

task record_buco;
	begin
		while (samples < 7504) @(negedge clk);
		select_key(1); // VIA at 938 ms
		expect_speech(18'h2c1a); // BACO
		while (samples < 33790) @(negedge clk);
		press(9'h032); // B
		while (samples < 42190) @(negedge clk);
		press(9'h01c); // A
		while (samples < 50590) @(negedge clk);
		press(9'h021); // C
		while (samples < 58990) @(negedge clk);
		press(9'h044); // O
		while (samples < 67390) @(negedge clk);
		press(9'h05a); // Controllo
		expect_speech(18'h377a); // Ora scrivi e controlla
		expect_speech(18'h2be1); // BUCO
		while (samples < 100000) @(negedge clk);
		if (dut.speech.active) $fatal(1, "unfinished BUCO recording");
		$fclose(pcm);
		$display("PASS Grillo BACO, Controllo and BUCO");
		$finish;
	end
endtask

initial begin : run_firmware
	if (!$value$plusargs("image=%s", path)) $fatal(1, "expected +image=...");
	if (!$value$plusargs("model=%s", model)) $fatal(1, "expected +model=...");
	us81 = model == "snspellub";
	uk81 = model == "snspelluka";
	spanish = model == "snspellsp";
	french = model == "snspellfr";
	reading = model == "snread";
	math84 = model == "snmatha";
	math_patent = model == "snmathp";
	math = math84 || math_patent || model == "snmath";
	english = !(math || reading || french || spanish || model == "snspellit");
	case (model)
		"snspell", "snspellua", "snspelluk", "snspelljp", "snspellsp", "snspellp":
			expected_chip = TMC0281;
		"snspellub": expected_chip = TMC0281D;
		default: expected_chip = CD2801;
	endcase
	size = (us81 || uk81 || french || model == "snspellit") ? 94808 : 111192;
	fd = $fopen(path, "rb");
	if (fd == 0 || $fread(image, fd) != size) $fatal(1, "bad image");
	$fclose(fd);
	if ($value$plusargs("pcm=%s", path)) pcm = $fopen(path, "wb");
	repeat (8) @(negedge clk);
	reset = 0;
	load();
	if ($test$plusargs("buco")) begin
		record_buco();
		disable run_firmware;
	end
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
	if (math || reading) begin
		// The longer introductions ignore Go at the spelling units' 1.5 s mark.
		while (samples < 32800) @(negedge clk);
		select_key(math ? 29 : 1);
		while (samples < 64000) @(negedge clk);
	end else while (samples < 49000) @(negedge clk);
	if (voice < 10000 || transfers < 1000 || frames < 50) $fatal(1, "missing speech after Go");
	if (pcm != 0) $fclose(pcm);
	pcm = 0;
	if (math || reading) begin
		// First exercise from the matching MAME run, including the Read word BLOCK.
		if (visible !== (reading ? 144'h0000_0000_0000_0000_3070_0039_003f_0038_038f :
		                 math_patent ? 144'h00c8_0300_0000_0000_03c0_00fd_0000_0000_0000 :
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
	if (reading) repeat (clocks_ms(1000)) @(negedge clk);
	if (!powered || visible !== prompt) $fatal(1, "power on %h", digits);
	reset = 1;
	repeat (8) @(negedge clk);
	reset = 0;
	repeat (clocks_ms(reading ? 1200 : 200)) @(negedge clk);
	if (visible !== prompt || !panel_enabled || dut.speech.chip !== expected_chip)
		$fatal(1, "OSD reset");
	$display("PASS machine selection, boot, start, %0d speech frames, PS/2 power off, pad wake and reset", frames);
	$finish;
end
initial #850000000 $fatal(1, "firmware timeout");
endmodule
