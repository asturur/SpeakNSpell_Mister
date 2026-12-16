// The 20 MHz MiSTer PLL drives all logic. Four 640 kHz ticks per 125
// clocks also give two TMS0270 ticks and one TMS6100 tick.
module grillo (
	input          clk,
	input          reset,
	input   [10:0] ps2_key,
	input          patent_filter,
	input    [7:0] pad,
	output   [5:0] focus,
	output  [39:0] pressed,
	input          download, cart_download,
	input          wr,
	input   [26:0] addr,
	input    [7:0] data,
	output [143:0] digits,
	output signed [15:0] audio,
	output         eight_digits, read_mode,
	output reg     powered
);

reg [6:0] phase;
always @(posedge clk)
	if (reset || phase == 124) phase <= 0;
	else phase <= phase + 1'b1;

wire ce_640k = phase == 30 || phase == 61 || phase == 92 || phase == 124;
wire ce_320k = phase == 61 || phase == 124;
wire ce_160k = phase == 124;

wire [15:0] r, o;
wire [4:0] k, vss;
reg [7:0] ms_count;
wire ms_tick = ce_160k && ms_count == 159;
always @(posedge clk)
	if (reset || ms_tick) ms_count <= 0;
	else if (ce_160k) ms_count <= ms_count + 1'b1;

wire [39:0] pad_keys;
wire math_mode, wake;
wire busy, done, valid, firmware, tmc0281;

// Only a verified spelling or reading machine has a cartridge slot.
wire load_cart = cart_download && firmware && !math_mode;
wire restart = reset || download || load_cart;
grillo_pad navigator (
	.math_mode(math_mode),
	.clk(clk), .reset(restart || done),
	.ms_tick(ms_tick), .powered(powered),
	.pad(pad), .focus(focus), .held(pad_keys)
);

grillo_keyboard keyboard (
	.math_mode(math_mode), .wake(wake),
	.pad_keys(pad_keys), .pressed(pressed),
	.clk(clk), .reset(reset), .ps2_key(ps2_key),
	.rows(r[7:0]), .k(k), .vss(vss)
);

wire m0, m1, serial, pdc;
wire [3:0] rom_add, ctl, ctl_in;
wire [15:0] cpu_r, cpu_o, test_r, test_o;
wire run = firmware && powered && !restart;
assign r = firmware ? cpu_r : test_r;
assign o = firmware ? cpu_o : test_o;

tms0270 cpu (
	.clk(clk), .reset(!run), .ce(ce_320k),
	.wr(download && wr && addr < 27'h5980), .addr(addr[14:0]), .data(data),
	.k(k), .r(cpu_r), .o(cpu_o), .ctl(ctl), .pdc(pdc), .ctl_in(ctl_in)
);

// The speech chip produces one sample every 80 speech clocks.
reg [6:0] divider;
wire ce_sample = ce_640k && divider == 79;
always @(posedge clk)
	if (!run || ce_sample) divider <= 0;
	else if (ce_640k) divider <= divider + 1'b1;

wire signed [15:0] pcm, patent_pcm;
cd2801 speech (
	.tmc0281(tmc0281),
	.clk(clk), .reset(!run), .ce_sample(ce_sample),
	.ctl(ctl), .pdc(pdc), .ctl_out(ctl_in),
	.m0(m0), .m1(m1), .rom_add(rom_add), .data_bit(serial),
	.sample(pcm), .patent_sample(patent_pcm), .busy(), .talk_status()
);
// Switch only at a sample boundary. Both filters stay warm.
reg use_patent;
always @(posedge clk)
	if (!run || ce_sample) use_patent <= patent_filter;
assign audio = !run ? 16'sd0 : use_patent ? patent_pcm : pcm;

grillo_vsm voice_memory (
	.clk(clk), .reset(reset), .ce_160k(ce_160k),
	.download(download), .cart_download(load_cart), .wr(wr), .addr(addr), .data(data),
	.m0(m0), .m1(m1), .rom_add(rom_add), .serial(serial),
	.busy(busy), .done(done), .valid(valid), .firmware(firmware), .tmc0281(tmc0281),
	.eight_digits(eight_digits), .read_mode(read_mode), .math_mode(math_mode)
);

// Use the diagnostic while waiting for a verified firmware image.
grillo_test diagnostic (
	.clk(clk), .reset(reset || !powered || firmware), .ce(ce_320k),
	.busy(busy), .done(done), .valid(valid),
	.k(k), .vss(vss), .r(test_r), .o(test_o)
);

// R13 falling edge disconnects power. The On key bypasses the matrix scan.
reg last_r13;
always @(posedge clk) begin
	last_r13 <= r[13] && !busy && !done && !restart;
	if (restart || wake) powered <= 1;
	else if (last_r13 && !r[13]) powered <= 0;
end

// Route O pins to the 14 bars, decimal point and comma tail. Retain the
// last pattern strobed into each grid between passes of the scanner.
wire [15:0] segments = math_mode ?
    {o[12], o[0], o[10], o[7], o[8], o[9], o[11], o[6],
     o[3], o[14], o[4], o[13], o[1], o[2], o[5], o[15]} :
    {o[12], o[15], o[10], o[7], o[8], o[9], o[11], o[6],
     o[13], o[3], o[14], o[0], o[1], o[2], o[4], o[5]};

// Firmware alternates filament pulses with grid strobes. Accumulate a
// 20 ms exposure (160 audio ticks) so a brief low R15 doesn't blank it.
reg [7:0] exposure;
reg filament;
wire refresh = ce_sample && exposure == 159;
always @(posedge clk) begin
	if (!run || refresh) begin
		exposure <= 0;
		filament <= 0;
	end else begin
		if (ce_sample) exposure <= exposure + 1'b1;
		if (r[15]) filament <= 1;
	end
end

genvar i;
generate
	for (i = 0; i < 9; i = i + 1) begin : grid
		reg [15:0] held, lit;
		always @(posedge clk) begin
			if (!run || refresh) lit <= 0;
			else if (r[i]) lit <= lit | segments;

			if (reset || !powered || done || load_cart) held <= 0;
			else if (!firmware && r[i]) held <= segments;
			else if (refresh) held <= filament ? lit : 0;
		end
		assign digits[16*i +: 16] = held;
	end
endgenerate

endmodule
