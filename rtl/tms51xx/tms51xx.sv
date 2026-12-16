// Author: Andrea Bogazzi

// TI TMC0281 and CD2801. The board supplies a 640 kHz oscillator enable.
// Four oscillator periods form a T slot, 20 slots form an 8 kHz sample.
// Launch ROM commands on the rising edge and sample data on the falling edge.
module tms51xx (
	input         clk, reset, ce, tmc0281,
	input   [3:0] ctl,
	input         pdc,
	output  [3:0] ctl_out,
	output        rom_rise, rom_fall, m0, m1,
	output  [3:0] rom_add,
	input         data_bit,
	output        talk_status, sample_ce,
	output signed [15:0] sample
);

reg [1:0] phase;
reg [4:0] t;
wire tick = ce && phase == 3;
assign rom_rise = ce && phase == 1;
assign rom_fall = tick;
assign sample_ce = tick && t == 16;
always @(posedge clk) begin
	if (reset) begin
		phase <= 0;
		t <= 17;
	end else if (ce) begin
		phase <= phase + 1'b1;
		if (tick) t <= t == 20 ? 5'd1 : t + 1'b1;
	end
end

wire clear, speak, slow, frame_read, active;
wire [2:0] ip;
wire [3:0] pc;
wire [4:0] code;
wire write_cycle, clear_params, zero_high, inhibit, unvoiced, pitch_zero;
wire quiet = reset || clear || !active;
wire signed [9:0] coefficient;
wire [7:0] pitch;
wire signed [7:0] excitation;
wire signed [13:0] y;

tms51xx_ctrl ctrl (
	.clk(clk), .reset(reset), .rise(rom_rise), .tick(tick), .pdc(pdc), .ctl(ctl), .ctl_out(ctl_out),
	.talk_status(talk_status), .frame_read(frame_read), .data_bit(data_bit),
	.m0(m0), .m1(m1), .rom_add(rom_add), .clear(clear), .speak(speak), .slow(slow)
);

tms51xx_frame frame (
	.clk(clk), .reset(reset || clear), .tick(tick), .t(t),
	.speak(speak), .slow(slow), .data_bit(data_bit), .read_bit(frame_read),
	.talk_status(talk_status), .active(active), .ip(ip), .pc(pc),
	.write_cycle(write_cycle), .code(code), .clear_params(clear_params),
	.zero_high(zero_high), .inhibit(inhibit), .unvoiced(unvoiced), .pitch_zero(pitch_zero)
);

tms51xx_interp interp (
	.clk(clk), .reset(quiet), .tick(tick), .tmc0281(tmc0281), .t(t),
	.ip(ip), .pc(pc), .code(code), .write_cycle(write_cycle),
	.clear_params(clear_params), .zero_high(zero_high), .inhibit(inhibit),
	.coefficient(coefficient), .pitch(pitch)
);

tms51xx_exc exc (
	.clk(clk), .reset(quiet), .tick(tick), .t(t), .tmc0281(tmc0281),
	.unvoiced(unvoiced), .pitch_zero(pitch_zero), .pitch(pitch), .excitation(excitation)
);

tms51xx_lattice lattice (
	.clk(clk), .reset(quiet), .tick(tick), .t(t), .coefficient(coefficient),
	.excitation(excitation), .y(y)
);

tms51xx_dac dac (
	.clk(clk), .reset(quiet), .strobe(sample_ce), .y(y), .sample(sample)
);
endmodule
