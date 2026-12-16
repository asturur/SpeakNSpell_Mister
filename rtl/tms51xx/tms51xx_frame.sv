// Author: Andrea Bogazzi

// TI 4,403,965 Figs. 5-8. Each parameter count starts at T17.
// A reads the previous target, then replaces its code in IC0. B writes
// the interpolated value. PC12 supplies the extra sample in each period.
module tms51xx_frame (
	input        clk, reset, tick,
	input tms51xx_pkg::chip_t chip,
	input  [4:0] t,
	input        speak, slow, data_bit,
	output       read_bit, talk_status,
	output reg   active,
	output reg [2:0] ip,
	output reg [3:0] pc,
	output       write_cycle,
	output [4:0] code,
	output       clear_params, inhibit, unvoiced, pitch_zero,
	output reg   zero_high
);

reg enabled, slow_mode;
reg [1:0] cycle;
reg [4:0] codes [0:11];
reg [4:0] bits;
reg silence, stop, repeat_frame, uv, old_uv, old_silence, first;
wire last_pc = pc == 12;
// Slow speech repeats A three times. Replace the code on the last A
// so each pass still interpolates from the same target.
wire load_a = cycle == (slow_mode ? 2 : 0);
assign write_cycle = cycle == (slow_mode ? 3 : 1);
wire end_pc = last_pc ? cycle == (slow_mode ? 1 : 0) : write_cycle;
wire boundary = tick && t == 16 && last_pc && end_pc && ip == 7;
assign talk_status = enabled || active;
assign code = last_pc ? 5'd0 : codes[pc];
assign clear_params = first;
assign unvoiced = old_uv;

// TMC0281 approximation from MAME's INTERP BUG1 note. An inhibited
// transition into unvoiced speech can carry over into the first silent
// frame. TMC0281D and the later CD2801 let the energy decay normally.
reg previous_inhibit;
wire hold_silence = chip == tms51xx_pkg::TMC0281 && previous_inhibit &&
                    old_uv && !old_silence && silence;
assign inhibit = (old_uv != uv) || (old_silence && !silence) || hold_silence;
assign pitch_zero = ip == 7 && last_pc && inhibit;

// The repeat flag and pitch share a six-bit transfer. Each bit occupies
// two slots. Requests end at T11 and the last bit is captured at T12.
wire [4:0] begin_t = pc == 1 ? 1 : pc == 2 || pc == 3 ? 3 :
                     pc >= 9 ? 7 : 5;
wire present = pc == 0 || (!silence && !stop &&
               (pc == 1 || (!repeat_frame && (pc < 6 || !uv))));
wire loading = active && ip == 0 && load_a && !last_pc && present;
assign read_bit = loading && t >= begin_t && t <= 11 && t[0];
wire [5:0] shifted = {bits, data_bit};

integer i;
always @(posedge clk) begin
	if (reset) begin
		ip <= 0;
		pc <= 0;
		cycle <= 0;
		enabled <= 0;
		active <= 0;
		slow_mode <= 0;
		first <= 1;
		old_silence <= 1;
		previous_inhibit <= 0;
		old_uv <= 1;
		silence <= 1;
		stop <= 0;
		uv <= 1;
		repeat_frame <= 0;
		zero_high <= 1;
		bits <= 0;
		for (i = 0; i < 12; i = i+1) codes[i] <= 0;
	end else if (tick) begin
		if (t == 16) begin
			if (end_pc) begin
				cycle <= 0;
				if (last_pc) begin
					ip <= ip + 1'b1;
					pc <= 0;
				end else pc <= pc + 1'b1;
			end else cycle <= cycle + 1'b1;
		end
		if (boundary) begin
			active <= enabled;
			first <= !active || !enabled;
			previous_inhibit <= active && inhibit;
			old_silence <= !active || silence;
			old_uv <= !active || uv;
		end
		if (speak) begin
			enabled <= 1;
			slow_mode <= slow;
		end
		if (t == 17) bits <= 0;
		if (loading && t > begin_t && t <= 12 && !t[0]) begin
			bits <= shifted[4:0];
			if (t == 12) begin
				codes[pc] <= shifted[4:0];
				if (pc == 0) begin
					silence <= shifted[3:0] == 0;
					stop <= shifted[3:0] == 15;
					if (shifted[3:0] == 15) enabled <= 0;
				end
				if (pc == 1) begin
					repeat_frame <= shifted[5];
					uv <= shifted[4:0] == 0;
				end
			end
		end
		// Only the first IC0 starts with all twelve registers cleared.
		if (t == 16 && last_pc && end_pc && ip == 0 && active) begin
			first <= 0;
			zero_high <= uv && !silence && !stop;
		end
	end
end

endmodule
