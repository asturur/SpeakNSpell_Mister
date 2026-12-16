// Drive the host bus and return a bit at each ROM read strobe.
module speech_probe;
reg clk = 0, reset = 1, pdc = 0, ce = 1, serial = 1;
import tms51xx_pkg::*;
chip_t chip = CD2801;
reg [3:0] ctl = 0;
wire m0, m1, talk, rom_rise, rom_fall, sample_ce;
reg cs = 1;
wire [3:0] rom_add, ctl_out, ctl_oe;
wire signed [15:0] audio;
always #1 clk = ~clk;

tms51xx dut (
	.clk(clk), .reset(reset), .ce(ce), .chip(chip),
	.pdc(pdc), .cs(cs), .ctl(ctl), .ctl_out(ctl_out), .ctl_oe(ctl_oe), .talk_status(talk),
	.rom_rise(rom_rise), .rom_fall(rom_fall),
	.m0(m0), .m1(m1), .rom_add(rom_add), .data_bit(serial),
	.sample_ce(sample_ce), .sample(audio)
);

// Start with nonzero K5-K10 to expose stale coefficients. Follow a
// single unvoiced frame and a pair of unvoiced frames with silence.
localparam [126:0] stream = {
	4'd11, 1'b0, 5'd8, 5'd12, 5'd18, 4'd7, 4'd8, 4'd9, 4'd4, 4'd5, 3'd5, 3'd6, 3'd7,
	4'd12, 1'b1, 5'd7,
	4'd0,
	4'd10, 1'b0, 5'd0, 5'd17, 5'd14, 4'd9, 4'd10,
	4'd0,
	4'd10, 1'b1, 5'd0,
	4'd10, 1'b1, 5'd0,
	4'd0, 4'd0,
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
				if (bits >= $bits(stream)) $fatal(1,"read past stop");
				if (bits == 0) first_sample = samples;
				if (bits == 49 && samples - first_sample != frame_length)
					$fatal(1,"repeat frame timing");
				if (bits == 59 && samples - first_sample != 2*frame_length)
					$fatal(1,"silence timing");
				if (bits == 63 && samples - first_sample != 3*frame_length)
					$fatal(1,"unvoiced timing");
				if (bits == 123 && samples - first_sample != 9*frame_length)
					$fatal(1,"stop timing");
				serial <= stream[$high(stream)-bits];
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

// Energy code 10 after each B write, IP0 through IP7. IP0 finishes
// the previous frame. A held transition keeps that value until next IP0.
localparam [63:0] DECAY_0281 = {8'd21,8'd18,8'd15,8'd13,8'd9,8'd6,8'd3,8'd1};
localparam [63:0] DECAY_LATE = {8'd33,8'd28,8'd24,8'd21,8'd15,8'd11,8'd5,8'd2};

integer high_taps, nonzero;
task utterance(input bit slow);
	reg [2:0] checked;
	reg [63:0] decay;
	reg [7:0] expected;
	reg released;
	integer writes;
	begin
		checked = 0;
		writes = 0;
		released = 0;
		decay = chip == TMC0281 ? DECAY_0281 : DECAY_LATE;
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
			// First voiced frame has energy code 11 and K1 code 12.
			if (chip == TMC0281D && rom_fall && dut.ip == 1 && bits == 49 && dut.t == 18 && !dut.write_cycle) begin
				if (dut.pc == 0) begin
					if (dut.interp.target !== 10'sd47) $fatal(1,"0281D energy");
					checked[0] = 1;
				end
				if (dut.pc == 2) begin
					if (dut.interp.target !== -10'sd305) $fatal(1,"0281D K1");
					checked[1] = 1;
				end
			end
			if (chip == TMC0281D && dut.exc.address == 2 && !dut.unvoiced) begin
				if (dut.excitation !== 8'sd42) $fatal(1,"0281D chirp");
				checked[2] = 1;
			end
			if (rom_fall && dut.pc == 0 && dut.write_cycle && dut.t == 2) begin
				if (bits == 95 || bits == 119 || bits == 123) begin
					expected = decay[63-8*dut.ip -: 8];
					if (bits == 95 && chip == TMC0281) expected = 21;
					if (bits == 123) expected = 0;
					if (dut.interp.energy !== expected)
						$fatal(1,"chip %d bits %d IP%d energy %d expected %d",
						       chip, bits, dut.ip, dut.interp.energy, expected);
					writes = writes + 1;
				end
				if (bits == 99 && dut.ip == 0) begin
					if (dut.interp.energy !== 0) $fatal(1,"held energy persisted beyond silence");
					released = 1;
				end
			end
			if (rom_fall && dut.ip == 7 && dut.pc == 12 && dut.t == 1 &&
			    (bits == 95 || bits == 119 || bits == 123) &&
			    dut.pitch_zero !== (bits == 95 && chip == TMC0281))
				$fatal(1,"unexpected pitch reset after unvoiced speech");
			if (rom_fall && dut.ip == 7 && dut.pc == 12 && dut.t <= 6 && bits == 91) begin
				if (dut.coefficient !== 0) $fatal(1,"stale unvoiced K%0d",11-dut.t);
				high_taps = high_taps + 1;
			end
		end
		if (chip == TMC0281D && checked != 7) $fatal(1,"missing 0281D checks %b",checked);
		if (!released) $fatal(1,"missed IP0 after silence");
		if (writes != 24) $fatal(1,"expected 24 silence energy writes, got %d",writes);
		if (bits != $bits(stream) || high_taps < 6 || nonzero < 100) $fatal(1,"incomplete speech");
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
	chip = TMC0281D;
	reset = 0;
	utterance(0);
	$display("PASS TMC0281D energy, reflection and chirp selection");
	reset = 1;
	repeat (4) @(negedge clk);
	chip = TMC0281;
	reset = 0;
	utterance(0);
	reset = 1;
	repeat (4) @(negedge clk);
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
	$display("PASS TMC0281 silence hold, TMC0281D and CD2801 decay, IP0 release and pitch reset");
	$display("PASS TMS51xx clocks, CTL, pause/resume, normal and slow frames, repeat, silence and K5-K10");
	$finish;
end
initial #2500000 $fatal(1, "speech timeout");
endmodule
