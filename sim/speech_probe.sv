// Drive the host bus and return a bit at each ROM read strobe.
module speech_probe;
reg clk = 0, reset = 1, pdc = 0, ce = 1, serial = 1, variant = 0;
reg [3:0] ctl = 0;
wire m0, m1, talk, rom_rise, rom_fall, sample_ce;
reg cs = 1;
wire [3:0] rom_add, ctl_out, ctl_oe;
wire signed [15:0] audio;
always #1 clk = ~clk;

tms51xx dut (
	.clk(clk), .reset(reset), .ce(ce), .tmc0281(variant),
	.pdc(pdc), .cs(cs), .ctl(ctl), .ctl_out(ctl_out), .ctl_oe(ctl_oe), .talk_status(talk),
	.rom_rise(rom_rise), .rom_fall(rom_fall),
	.m0(m0), .m1(m1), .rom_add(rom_add), .data_bit(serial),
	.sample_ce(sample_ce), .sample(audio)
);

// Full voiced frame, repeat, silence, unvoiced, stop. The first K5-K10
// codes are deliberately nonzero to expose stale upper coefficients.
localparam [94:0] stream = {
	4'd11, 1'b0, 5'd8, 5'd12, 5'd18, 4'd7, 4'd8, 4'd9, 4'd4, 4'd5, 3'd5, 3'd6, 3'd7,
	4'd12, 1'b1, 5'd7,
	4'd0,
	4'd10, 1'b0, 5'd0, 5'd17, 5'd14, 4'd9, 4'd10,
	4'd15
};
integer loads = 0, branches = 0, reads = 0, bits = 0;
integer samples = 0, clocks = 0, slots = 0, last_read = -2;
integer frame_length, first_sample, frozen_bits;
always @(posedge clk) begin
	if (reset) begin
		clocks = 0;
		slots = 0;
		samples = 0;
		bits = 0;
		last_read = -2;
	end else if (ce) begin
		clocks = clocks + 1;
		if (rom_rise !== (clocks % 4 == 2)) $fatal(1,"ROM rising edge");
		if (rom_fall !== (clocks % 4 == 0)) $fatal(1,"ROM clock");
		if (sample_ce !== (clocks % 80 == 0)) $fatal(1,"DAC clock");
		if (sample_ce) samples = samples + 1;
		if (rom_fall) begin
			slots = slots + 1;
			if (m0 && m1) branches = branches + 1;
			else if (m1) begin
				if (rom_add !== 7) $fatal(1,"address");
				loads = loads + 1;
			end else if (m0 && dut.frame_read) begin
				if (slots - last_read < 2 || !dut.t[0] || dut.t > 11 || dut.ip != 0)
					$fatal(1,"serial timing");
				if (bits >= 95) $fatal(1,"read past stop");
				if (bits == 0) first_sample = samples;
				if (bits == 49 && samples - first_sample != frame_length)
					$fatal(1,"repeat frame timing");
				if (bits == 59 && samples - first_sample != 2*frame_length)
					$fatal(1,"silence timing");
				if (bits == 63 && samples - first_sample != 3*frame_length)
					$fatal(1,"unvoiced timing");
				if (bits == 91 && samples - first_sample != 4*frame_length)
					$fatal(1,"stop timing");
				serial <= stream[94-bits];
				last_read = slots;
				bits = bits + 1;
			end else if (m0) begin
				reads = reads + 1;
				serial <= 1;
			end
		end
	end
end

task send(input [3:0] cmd);
	begin
		ctl = cmd;
		pdc = 1;
		repeat (4) @(negedge clk);
		pdc = 0;
		repeat (12) @(negedge clk);
	end
endtask

integer high_taps, nonzero;
task utterance(input bit slow);
	begin
		frame_length = slow ? 400 : 200;
		send(slow ? 4'h6 : 4'ha);
		if (!talk) $fatal(1,"SPEAK");
		send(4'he);
		send(0);
		if (ctl_out !== 1 || ctl_oe !== 1) $fatal(1,"test talk");
		send(0);
		if (ctl_oe !== 0) $fatal(1,"CTL release");
		high_taps = 0;
		nonzero = 0;
		while (talk) begin
			@(negedge clk);
			if (sample_ce && audio != 0) nonzero = nonzero + 1;
			if (rom_fall && dut.t == 1 && dut.ip == 1 && dut.pc == 0 && !dut.write_cycle) begin
				if (bits == 49 && (dut.frame.codes[1] !== 8 || dut.frame.codes[2] !== 12 ||
				                  dut.frame.codes[11] !== 7)) $fatal(1,"voiced fields");
				if (bits == 59 && (dut.frame.codes[1] !== 7 || dut.frame.codes[2] !== 12 ||
				                  dut.frame.codes[11] !== 7)) $fatal(1,"repeat lost K fields");
			end
			if (rom_fall && dut.ip == 7 && dut.pc == 12 && dut.t <= 6 && bits == 91) begin
				if (dut.coefficient !== 0) $fatal(1,"stale unvoiced K%0d",11-dut.t);
				high_taps = high_taps + 1;
			end
		end
		if (bits != 95 || high_taps < 6 || nonzero < 100) $fatal(1,"incomplete speech");
	end
endtask

initial begin
	repeat (8) @(negedge clk);
	reset = 0;
	cs = 0;
	send(4'ha);
	if (talk || ctl_oe !== 0) $fatal(1,"deselected SPEAK");
	cs = 1;
	send(4'h2);
	send(4'h7);
	if (loads != 1 || reads != 0) $fatal(1,"address transfer");
	utterance(0);
	if (reads != 1) $fatal(1,"dummy read");
	send(4'hc);
	if (branches != 1) $fatal(1,"read and branch");
	send(4'h8);
	send(4'h4);
	send(0);
	if (ctl_out !== 8 || ctl_oe !== 15) $fatal(1,"read buffer");
	send(0);
	reset = 1;
	repeat (4) @(negedge clk);
	variant = 1;
	reset = 0;
	utterance(1);
	send(4'ha);
	send(0);
	if (talk || audio !== 0) $fatal(1,"host reset");
	reset = 1;
	repeat (8) @(negedge clk);
	reset = 0;
	// Halt in the middle of the pitch field, then finish the same frame.
	send(4'ha);
	while (bits < 6) @(negedge clk);
	send(0);
	frozen_bits = bits;
	repeat (500) @(negedge clk);
	if (talk || bits != frozen_bits || audio !== 0) $fatal(1,"RESET failed to hold");
	send(4'he);
	send(0);
	if (ctl_out !== 0 || ctl_oe !== 1) $fatal(1,"paused TEST TALK");
	send(0);
	send(4'ha);
	while (bits < 49) @(negedge clk);
	repeat (12) @(negedge clk);
	if (!talk || dut.frame.codes[1] !== 8 || dut.frame.codes[2] !== 12 ||
	    dut.frame.codes[11] !== 7) $fatal(1,"SPEAK lost partial frame");
	$display("PASS TMS51xx clocks, CTL, pause/resume, normal and slow frames, repeat, silence and K5-K10");
	$finish;
end
initial #1000000 $fatal(1, "speech timeout");
endmodule
