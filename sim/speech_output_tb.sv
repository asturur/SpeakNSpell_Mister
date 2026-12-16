// Author: Andrea Bogazzi

module speech_output_tb;
reg clk = 0, reset = 1, tick = 0;
always #1 clk = ~clk;
reg [4:0] t;
reg tmc0281 = 0, unvoiced = 0, pitch_zero = 0;
reg [7:0] pitch = 100;
wire signed [7:0] excitation;
tms51xx_exc exc (.*);

reg signed [13:0] y;
wire signed [15:0] sample;
tms51xx_dac dac (.clk(clk), .reset(reset), .strobe(tick), .y(y), .sample(sample));

integer i, level, magnitude, expected;
initial begin
	// TI US 4,403,965, Table III, code 03 (ten-bit two's complement).
	if (tms51xx_pkg::k_tab(0, 8, 3) !== 10'h3ed) $fatal(1,"CD2801 K9");
	repeat (3) @(negedge clk);
	reset = 0;
	t = 12;
	tick = 1;
	for (i = 0; i < 102; i = i+1) begin
		@(negedge clk);
		if ((i == 1 || i == 101) && excitation !== 43) $fatal(1,"CD2801 chirp");
		if (i >= 41 && i <= 100 && excitation !== 0) $fatal(1,"chirp wrapped at %0d",i);
	end
	tmc0281 = 1;
	pitch_zero = 1;
	@(negedge clk);
	pitch_zero = 0;
	repeat (2) @(negedge clk);
	if (excitation !== 42) $fatal(1,"TMC0281 chirp");
	unvoiced = 1;
	for (i = 0; i < 100; i = i+1) begin
		@(negedge clk);
		if (excitation !== 64 && excitation !== -64) $fatal(1,"unvoiced level");
	end

	// Both polarities have a zero code. Check truncation and saturation.
	for (i = -8192; i < 8192; i = i+1) begin
		y = i[13:0];
		@(negedge clk);
		level = i < 0 ? -1-i : i;
		magnitude = level >= 2048 ? 127 : level/16;
		expected = (i < 0 ? -256 : 256) * magnitude;
		if (sample !== expected[15:0]) $fatal(1,"DAC %0d got %0d",i,sample);
	end
	tick = 0;
	y = 0;
	@(negedge clk);
	if (sample !== 32512) $fatal(1,"DAC hold");
	$display("PASS both chirps, pitch restart, noise levels and 16384 DAC codes");
	$finish;
end
endmodule
