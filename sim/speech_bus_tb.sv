// Author: Andrea Bogazzi

// TMS5100 data manual, Figures 1-3. One clock per oscillator period.
module speech_bus_tb;
reg clk = 0, reset = 1, pdc = 0;
reg [3:0] ctl;
wire [3:0] result, drive, add, data_out, data_oe;
wire m0, m1, rise, fall, talk, sample_ce, rd;
wire [17:0] address;
wire signed [15:0] audio;
reg [7:0] q;
reg [7:0] memory [0:127];
always #1 clk = ~clk;
always @(posedge clk) begin
	if (rd) begin
		if (address >= 128) $fatal(1, "unexpected ROM address %h", address);
		q <= memory[address[6:0]];
	end
end

tms51xx speech (
	.clk(clk), .reset(reset), .ce(1'b1), .chip(tms51xx_pkg::TMC0281),
	.ctl(ctl), .pdc(pdc), .cs(1'b1), .ctl_out(result), .ctl_oe(drive),
	.rom_rise(rise), .rom_fall(fall), .m0(m0), .m1(m1), .rom_add(add),
	.data_bit(data_oe[3] ? data_out[3] : 1'b1),
	.talk_status(talk), .sample_ce(sample_ce), .sample(audio)
);

tms6100 memory_chip (
	.clk(clk), .reset(reset), .rise(rise), .fall(fall),
	.m0(m0), .m1(m1), .add(add), .cs_n(1'b0),
	.data_out(data_out), .data_oe(data_oe),
	.banks(16'b1), .rom_read(rd), .rom_addr(address), .rom_data(q)
);

integer ends [0:24];
reg [48:0] expected [0:24];
integer length = 0, count = 0;
task append_frame(input integer size, input [48:0] frame);
	integer i;
	begin
		for (i = size-1; i >= 0; i = i-1) begin
			memory[length/8][length%8] = frame[i];
			length = length + 1;
		end
		expected[count] = frame;
		ends[count] = length;
		count = count + 1;
	end
endtask

// Minimum PDC high and low times of 6.25 us each.
task send(input [3:0] command);
	reg [3:0] previous_drive;
	begin
		previous_drive = drive;
		ctl = command;
		pdc = 1;
		// Fig. 3 specifies 1.25 ROM clocks for the CTL direction change.
		repeat (4) @(negedge clk);
		pdc = 0;
		@(negedge clk);
		if (drive !== previous_drive) $fatal(1, "early CTL change");
		@(negedge clk);
		previous_drive = drive;
		repeat (2) @(negedge clk);
		if (drive !== previous_drive) $fatal(1, "late CTL change");
	end
endtask

task load(input [19:0] start, input bit indirect);
	integer i;
	begin
		for (i = 0; i < 5; i = i+1) begin
			send(2);
			send(start[4*i +: 4]);
		end
		send(indirect ? 12 : 8);
		// Allow 400 us for a branch or 100 us for a direct read.
		repeat (indirect ? 248 : 56) @(negedge clk);
	end
endtask

task read_nibble(input [3:0] expected);
	begin
		repeat (4) send(8);
		send(4);
		send(0);
		if (drive !== 15 || result !== expected)
			$fatal(1, "nibble %h expected %h", result, expected);
		send(0);
		if (drive !== 0) $fatal(1, "CTL still driven after OUTPUT");
	end
endtask

// Reassemble the fields actually captured by the chip, including the
// repeat flag stored separately from the five pitch bits.
wire [48:0] decoded = {
	speech.frame.codes[0][3:0], speech.frame.repeat_frame, speech.frame.codes[1],
	speech.frame.codes[2], speech.frame.codes[3],
	speech.frame.codes[4][3:0], speech.frame.codes[5][3:0],
	speech.frame.codes[6][3:0], speech.frame.codes[7][3:0], speech.frame.codes[8][3:0],
	speech.frame.codes[9][2:0], speech.frame.codes[10][2:0], speech.frame.codes[11][2:0]
};
integer bits = 0, frames = 0, samples = 0, last_sample, voiced = 0;
integer frame_start = 0;
always @(posedge clk) begin
	if (!reset && fall && m0 && speech.frame_read) bits = bits + 1;
	if (!reset && sample_ce && speech.active) begin
		if (audio > 128 || audio < -128) voiced = voiced + 1;
		samples = samples + 1;
		if (speech.ip == 1 && speech.pc == 0 && !speech.write_cycle) begin
			if (frames >= count || bits !== ends[frames])
				$fatal(1, "frame %d got %d bits expected %d", frames, bits, ends[frames]);
			if ((decoded >> (49 - (bits - frame_start))) !== expected[frames])
				$fatal(1, "decoded HELP fields in frame %0d", frames);
			frame_start = bits;
			if (frames != 0 && samples - last_sample != 200) $fatal(1, "cadence");
			last_sample = samples;
			frames = frames + 1;
		end
	end
end

initial begin
	// TI's HELP example (Table 1, also US 4,189,779 Table V).
	// Put the printed pitch and repeat fields in serial order per §2.1.
	append_frame( 4,  4'b0000);
	append_frame(28, 28'b0100_0_00000_10011_01110_1001_0111);
	append_frame(10, 10'b0111_1_00000);
	append_frame(49, 49'b1101_0_10010_10000_10100_1000_0110_0111_1000_1010_100_101_010);
	append_frame(10, 10'b1101_1_10011);
	append_frame(10, 10'b1110_1_10011);
	append_frame(49, 49'b1101_0_10100_01101_01111_1010_1010_1001_0111_1000_100_101_101);
	append_frame(49, 49'b1101_0_10100_01110_01011_1000_1100_1101_1000_0100_100_011_101);
	append_frame(49, 49'b1101_0_10011_10001_01010_0110_1001_1111_1011_0101_010_000_110);
	append_frame(10, 10'b1011_1_10010);
	append_frame(49, 49'b1010_0_10010_01101_00111_1000_1100_1111_0111_0010_001_010_110);
	append_frame(10, 10'b1001_1_10000);
	append_frame(10, 10'b1001_1_01110);
	append_frame(10, 10'b1000_1_01101);
	append_frame(49, 49'b0010_0_01110_00101_00101_1101_1001_1110_0101_0111_001_011_011);
	append_frame( 4,  4'b0000);
	append_frame( 4,  4'b0000);
	append_frame( 4,  4'b0000);
	append_frame(28, 28'b0111_0_00000_10100_01011_1011_1000);
	append_frame(28, 28'b0111_0_00000_10001_01011_1011_0110);
	append_frame(10, 10'b0101_1_00000);
	append_frame(28, 28'b0011_0_00000_10011_00111_1010_0110);
	append_frame(28, 28'b0010_0_00000_10010_00101_1011_0101);
	append_frame( 4,  4'b0000);
	append_frame( 4,  4'b1111);
	// A branch to 0x0064 with both unused high bits set.
	memory[96] = 8'hc0;
	memory[97] = 8'h64;
	memory[100] = 8'hc5;
	memory[101] = 8'h9e;
	repeat (4) @(negedge clk);
	reset = 0;
	repeat (3) send(0);
	send(2);
	send(0);
	send(8);
	repeat (56) @(negedge clk);
	// Exercise all four alignments of PDC to the ROM clock.
	repeat (4) begin
		@(negedge clk);
		load(100, 0);
		read_nibble(5);
		read_nibble(12);
		read_nibble(14);
		read_nibble(9);
	end

	load(96, 1);
	read_nibble(5);
	read_nibble(12);

	load(0, 0);
	send(10);
	send(14);
	send(0);
	if (!talk || result !== 1 || drive !== 1) $fatal(1, "TEST TALK");
	while (talk) @(negedge clk);
	if (result !== 0 || drive !== 1 || bits != 538 || frames != 25 || samples != 5000 || voiced == 0)
		$fatal(1, "HELP end %d bits, %d frames, %d samples", bits, frames, samples);
	send(0);
	if (drive !== 0) $fatal(1, "CTL still driven after TEST TALK");
	$display("PASS TMS5100 and TMS6100 readback and HELP, 538 bits, 25 frames, 5000 samples");
	$finish;
end
initial #2000000 $fatal(1, "speech bus timeout");
endmodule
