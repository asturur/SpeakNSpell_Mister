module grillo_tb;
import tms51xx_pkg::*;
reg clk = 0, reset = 1, download = 0;
reg cart_download = 0, wr = 0;
reg [2:0] machine = 0;
reg [10:0] ps2 = 0;
wire [143:0] digits;
wire powered;
wire signed [15:0] audio;
always #1 clk = ~clk;
grillo dut (
	.clk(clk), .reset(reset), .pad(8'd0), .ps2_key(ps2),
	.focus(), .pressed(), .powered(powered),
	.eight_digits(), .read_mode(), .spanish(), .digits(digits),
	.machine(machine), .audio(audio),
	.cart_download(cart_download), .download(download),
	.wr(wr), .addr(27'd0), .data(8'ha5)
);

localparam [143:0] OPEN_OSD = 144'h0000_030f_00ed_003f_0000_2836_00f9_00f3_003f;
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

task select_machine(input [2:0] option, input chip_t expected);
	begin
		machine = option;
		download = 1;
		wr = 1;
		@(negedge clk);
		download = 0;
		wr = 0;
		machine = ~option;
		@(negedge clk);
		if (dut.speech.chip !== expected) $fatal(1, "wrong speech chip for machine %d",option);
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
	check_status(OPEN_OSD);
	tap(9'h01c); // A
	tap(9'h006); // Off
	check_status(OPEN_OSD);

	cart_download = 1;
	repeat (4) @(negedge clk);
	if (dut.load_cart) $fatal(1, "Module accepted without firmware");
	cart_download = 0;
	check_status(OPEN_OSD);

	// A single arbitrary byte is enough to release reset after download.
	download = 1;
	@(negedge clk);
	machine = 4;
	wr = 1;
	@(negedge clk);
	wr = 0;
	repeat (2) @(negedge clk);
	check_status(LOAD_ROM);
	download = 0;
	@(negedge clk);
	if (dut.run !== 1 || dut.math_mode !== 1 || dut.focus !== 29)
		$fatal(1, "Expected immediate Math boot");
	reset = 1;
	repeat (3) @(negedge clk);
	reset = 0;
	@(negedge clk);
	if (dut.run !== 1 || dut.math_mode !== 1) $fatal(1, "Machine lost across reset");

	machine = 0;
	download = 1;
	wr = 1;
	@(negedge clk);
	download = 0;
	wr = 0;
	@(negedge clk);
	if (dut.run !== 1 || dut.math_mode !== 0 || dut.focus !== 1)
		$fatal(1, "Expected Grillo on second download");
	select_machine(0, CD2801);   // Grillo
	select_machine(1, CD2801);   // Dictee
	select_machine(2, TMC0281);  // Spell
	select_machine(3, CD2801);   // Read
	select_machine(4, CD2801);   // Math
	select_machine(5, TMC0281);  // Spanish
	select_machine(6, TMC0281D); // US 1981
	select_machine(7, CD2801);   // UK 1981
	$display("PASS clocks, startup, unchecked firmware, all eight speech chip selections and reset");
	$finish;
end
endmodule
