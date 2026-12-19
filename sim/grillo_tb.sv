module grillo_tb;
import tms51xx_pkg::*;
reg clk = 0, reset = 1, download = 0;
reg cart_download = 0, wr = 0;
reg [26:0] addr = 0;
reg [7:0] data = 0;
wire panel_download;
wire [26:0] panel_addr;
reg [10:0] ps2 = 0;
wire [143:0] digits;
wire powered;
wire signed [15:0] audio;
always #1 clk = ~clk;
grillo dut (
	.clk(clk), .reset(reset), .pad(8'd0), .ps2_key(ps2),
	.focus(), .pressed(), .powered(powered),
	.eight_digits(), .read_mode(), .spanish(), .digits(digits),
	.panel_download(panel_download), .panel_addr(panel_addr), .audio(audio),
	.cart_download(cart_download), .download(download),
	.wr(wr), .addr(addr), .data(data)
);

localparam [143:0] LOAD_ROM  = 144'h0000_1836_003f_20f3_0000_030f_00f7_003f_0038;

task check_status(input [143:0] expected);
	begin
		if (digits !== expected || audio !== 0 || powered !== 1 || dut.run !== 0)
			$fatal(1, "Loader state: display %h, audio %d, power %b", digits, audio, powered);
	end
endtask

task tap(input [8:0] code);
	begin
		ps2 = {~ps2[10], 1'b1, code};
		repeat (1200) @(negedge clk);
		ps2 = {~ps2[10], 1'b0, code};
		repeat (1200) @(negedge clk);
	end
endtask

// Exercise both sizes, including the first and last byte of each section.
task load_preset(input [7:0] id, input integer length, input bit corrupt);
	integer i, panel_base;
	begin
		panel_base = 16 + ((id == 2 || id == 3 || id == 4 || id == 5) ? 39296 : 22912);
		download = 1;
		for (i = 0; i < length; i = i+1) begin
			addr = i[26:0];
			case (i)
				0: data = corrupt ? "X" : "S";
				1: data = "N";
				2: data = "S";
				3: data = "1";
				4: data = id;
				default: data = i < 16 ? 0 : i[7:0];
			endcase
			if (i % 997 == 0) begin
				wr = 0;
				@(negedge clk);
			end
			wr = 1;
			@(negedge clk);
			if (dut.run || audio !== 0) $fatal(1, "preset started at byte %d", i);
			if (corrupt || id > 7) begin
				if (dut.firmware_wr || panel_download) $fatal(1, "accepted invalid header");
			end else begin
				if (dut.firmware_wr !== (i >= 16 && i < panel_base))
					$fatal(1, "firmware strobe %d", i);
				if (dut.firmware_wr && dut.firmware_addr != i - 16)
					$fatal(1, "firmware address %d", i);
				if (panel_download !== (i >= panel_base))
					$fatal(1, "panel strobe %d", i);
				if (panel_download && panel_addr != i - panel_base)
					$fatal(1, "panel address %d", i);
			end
		end
		download = 0;
		wr = 0;
		repeat (3) @(negedge clk);
	end
endtask

task select_machine(input [2:0] id, input chip_t expected);
	integer size;
	begin
		size = (id == 2 || id == 3 || id == 4 || id == 5) ? 111192 : 94808;
		load_preset({5'd0, id}, size, 0);
		if (dut.selected !== id || dut.speech.chip !== expected || !dut.firmware)
			$fatal(1, "wrong machine %d", id);
		if (dut.voice_memory.rom[0] !== 8'h10 || dut.voice_memory.rom[16383] !== 8'h0f)
			$fatal(1, "first voice bank");
		if (size == 111192 && (dut.voice_memory.rom[16384] !== 8'h90 ||
		                       dut.voice_memory.rom[32767] !== 8'h8f))
			$fatal(1, "second voice bank");
		if (dut.focus !== (id == 4 ? 29 : 1)) $fatal(1, "wrong focus after load");
	end
endtask

integer speech = 0, cpu = 0, rom = 0, ms = 0, gap = 0;
initial begin
	repeat (5) @(negedge clk);
	reset = 0;
	repeat (80000) begin
		@(negedge clk);
		gap = gap + 1;
		if (dut.ce_640k) begin
			if (gap < 41 || gap > 42) $fatal(1, "speech tick spacing %d", gap);
			gap = 0;
		end
		if (dut.ce_320k !== (dut.ce_640k && speech % 2 == 1) ||
		    dut.ce_160k !== (dut.ce_640k && speech % 4 == 3))
			$fatal(1, "divider phase at speech tick %d", speech);
		ms = ms + dut.ms_tick;
		speech = speech + dut.ce_640k;
		cpu = cpu + dut.ce_320k;
		rom = rom + dut.ce_160k;
	end
	if (speech !== 1920 || cpu !== 960 || rom !== 480 || ms !== 3) $fatal(1, "clock enables");
	check_status(LOAD_ROM);
	tap(9'h01c); // A
	tap(9'h006); // Off
	check_status(LOAD_ROM);

	cart_download = 1;
	repeat (4) @(negedge clk);
	if (dut.load_cart) $fatal(1, "Module accepted without firmware");
	cart_download = 0;
	check_status(LOAD_ROM);

	// Automatic startup can transfer the entire preset while reset is high.
	reset = 1;
	select_machine(4, CD2801);
	if (dut.run || !dut.math_mode) $fatal(1, "Math boot under reset");
	reset = 0;
	@(negedge clk);
	if (!dut.run) $fatal(1, "reset did not release CPU");
	reset = 1;
	repeat (3) @(negedge clk);
	reset = 0;
	@(negedge clk);
	if (!dut.run || !dut.math_mode) $fatal(1, "machine lost across reset");

	load_preset(0, 94807, 0);
	check_status(LOAD_ROM);
	load_preset(0, 32, 1);
	check_status(LOAD_ROM);
	load_preset(8, 32, 0);
	check_status(LOAD_ROM);

	select_machine(0, CD2801);
	cart_download = 1;
	addr = 0;
	data = 8'hc7;
	wr = 1;
	@(negedge clk);
	cart_download = 0;
	wr = 0;
	@(negedge clk);
	if (!dut.voice_memory.cart_present || dut.voice_memory.rom[32768] !== 8'hc7)
		$fatal(1, "module write after preset");

	select_machine(1, CD2801);   // Dictee
	if (dut.voice_memory.cart_present) $fatal(1, "preset retained module");
	select_machine(2, TMC0281);  // Spell
	select_machine(3, CD2801);   // Read
	select_machine(4, CD2801);   // Math
	select_machine(5, TMC0281);  // Spanish
	select_machine(6, TMC0281D); // US 1981
	select_machine(7, CD2801);   // UK 1981
	$display("PASS clocks, startup, preset switching, module ejection, all eight machines and reset");
	$finish;
end
endmodule
