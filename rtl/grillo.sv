// The board and video share the 26 2/3 MHz PLL output.
module grillo (
	input          clk,
	input          reset,
	input   [10:0] ps2_key,
	output         panel_download,
	output  [26:0] panel_addr,
	input    [7:0] pad,
	output   [5:0] focus,
	output  [39:0] pressed,
	input          download, cart_download,
	input          wr,
	input   [26:0] addr,
	input    [7:0] data,
	output reg [143:0] digits,
	output signed [15:0] audio,
	output         eight_digits, read_mode, spanish,
	output reg     powered
);

// Three speech ticks per 125 clocks. Divide those enables by two
// and four so CPU and voice memory ticks stay aligned with speech.
reg [6:0] phase;
reg [1:0] divider;
wire ce_640k = phase == 41 || phase == 82 || phase == 124;
wire ce_320k = ce_640k && divider[0];
wire ce_160k = ce_640k && divider == 3;

always @(posedge clk) begin
	if (reset || phase == 124) phase <= 0;
	else phase <= phase + 1'b1;
	if (reset) divider <= 0;
	else if (ce_640k) divider <= divider + 1'b1;
end

wire [15:0] r, o;
wire [4:0] k;
reg [7:0] ms_count;
wire ms_tick = ce_160k && ms_count == 159;
always @(posedge clk)
	if (reset || ms_tick) ms_count <= 0;
	else if (ce_160k) ms_count <= ms_count + 1'b1;

wire [39:0] pad_keys;
wire wake;

// Machine IDs are part of the SNS1 file format.
localparam [2:0] GRILLO = 0, DICTEE = 1, SPELL = 2, READ_UNIT = 3, MATH = 4,
                 SPANISH = 5, SPELL_US81 = 6, SPELL_UK81 = 7;
wire [2:0] selected;
wire firmware, firmware_wr;
wire [26:0] firmware_addr;
wire two_banks = selected == SPELL || selected == SPANISH || selected == READ_UNIT || selected == MATH;

sns_loader loader(
    .clk            ( clk            ),
    .download       ( download       ),
    .wr             ( wr             ),
    .addr           ( addr           ),
    .data           ( data           ),
    .two_banks      ( two_banks      ),
    .machine        ( selected       ),
    .ready          ( firmware       ),
    .firmware_wr    ( firmware_wr    ),
    .firmware_addr  ( firmware_addr  ),
    .panel_download ( panel_download ),
    .panel_addr     ( panel_addr     )
);

import tms51xx_pkg::*;
chip_t speech_chip;
always @* begin
	case (selected)
		SPELL, SPANISH: speech_chip = TMC0281;
		SPELL_US81:     speech_chip = TMC0281D;
		default:        speech_chip = CD2801; // Grillo, Dictee, Read, Math and UK 1981
	endcase
end

assign spanish = selected == SPANISH;
assign read_mode = selected == READ_UNIT;
wire math_mode = selected == MATH;
assign eight_digits = selected != GRILLO && !math_mode && !read_mode;

wire load_cart = cart_download && firmware && !math_mode;
wire restart = reset || download || load_cart;
grillo_pad navigator(
    .math_mode ( math_mode ),
    .spanish   ( spanish   ),
    .clk       ( clk       ),
    .reset     ( restart   ),
    .ms_tick   ( ms_tick   ),
    .powered   ( powered   ),
    .pad       ( pad       ),
    .focus     ( focus     ),
    .held      ( pad_keys  )
);

grillo_keyboard keyboard(
    .math_mode ( math_mode ),
    .spanish   ( spanish   ),
    .wake      ( wake      ),
    .pad_keys  ( pad_keys  ),
    .pressed   ( pressed   ),
    .clk       ( clk       ),
    .reset     ( reset     ),
    .ps2_key   ( ps2_key   ),
    .rows      ( r[7:0]    ),
    .k         ( k         )
);

wire m0, m1, serial, pdc;
wire [3:0] rom_add, ctl, ctl_out, ctl_oe;
wire run = firmware && powered && !restart;

tms0270 cpu(
    .clk    ( clk                                     ),
    .reset  ( !run                                    ),
    .ce     ( ce_320k                                 ),
    .wr     ( firmware_wr && firmware_addr < 27'h5980 ),
    .addr   ( firmware_addr[14:0]                     ),
    .data   ( data                                    ),
    .k      ( k                                       ),
    .r      ( r                                       ),
    .o      ( o                                       ),
    .ctl    ( ctl                                     ),
    .pdc    ( pdc                                     ),
    .ctl_in ( ctl_out & ctl_oe                        )
);

wire ce_sample, rom_rise, rom_fall;
wire signed [15:0] pcm;
tms51xx speech(
    .clk         ( clk         ),
    .reset       ( !run        ),
    .ce          ( ce_640k     ),
    .chip        ( speech_chip ),
    .ctl         ( ctl         ),
    .pdc         ( pdc         ),
    .cs          ( r[12]       ),
    .ctl_out     ( ctl_out     ),
    .ctl_oe      ( ctl_oe      ),
    .rom_rise    ( rom_rise    ),
    .rom_fall    ( rom_fall    ),
    .m0          ( m0          ),
    .m1          ( m1          ),
    .rom_add     ( rom_add     ),
    .data_bit    ( serial      ),
    .sample_ce   ( ce_sample   ),
    .sample      ( pcm         ),
    .talk_status (             )
);
assign audio = run ? pcm : 16'sd0;

wire [26:0] vsm_addr = load_cart ? addr : firmware_addr;
wire vsm_wr = load_cart ? wr : firmware_wr;

grillo_vsm voice_memory(
    .clk           ( clk       ),
    .reset         ( !run      ),
    .two_banks     ( two_banks ),
    .download      ( download  ),
    .cart_download ( load_cart ),
    .wr            ( vsm_wr    ),
    .addr          ( vsm_addr  ),
    .data          ( data      ),
    .rise          ( rom_rise  ),
    .fall          ( rom_fall  ),
    .m0            ( m0        ),
    .m1            ( m1        ),
    .rom_add       ( rom_add   ),
    .serial        ( serial    )
);

// R13 falling edge disconnects power. The On key bypasses the matrix scan.
reg last_r13;
always @(posedge clk) begin
	last_r13 <= run && r[13];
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

// Grid zero (bits 15:0) is the leftmost character.
localparam [143:0] LOAD_ROM = 144'h0000_1836_003f_20f3_0000_030f_00f7_003f_0038;

reg [143:0] lit;
integer i;
always @(posedge clk) begin
	if (!run || refresh) lit <= 0;
	else for (i = 0; i < 9; i = i + 1)
		if (r[i]) lit[16*i +: 16] <= lit[16*i +: 16] | segments;
end

always @(posedge clk) begin
	if (!firmware) digits <= LOAD_ROM;
	else if (!run) digits <= 0;
	else if (refresh) digits <= filament ? lit : 144'd0;
end

endmodule
