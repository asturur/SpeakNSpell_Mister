//============================================================================
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//
//  This program is distributed in the hope that it will be useful, but WITHOUT
//  ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
//  FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for
//  more details.
//
//  You should have received a copy of the GNU General Public License along
//  with this program; if not, write to the Free Software Foundation, Inc.,
//  51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
//
//============================================================================

module emu
(
	`include "sys/emu_ports.vh"
);

///////// Default values for ports not used in this core /////////

assign ADC_BUS  = 'Z;
assign USER_OUT = '1;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;
assign {SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CLK, SDRAM_CKE, SDRAM_DQML, SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS} = 'Z;
assign {DDRAM_CLK, DDRAM_BURSTCNT, DDRAM_ADDR, DDRAM_DIN, DDRAM_BE, DDRAM_RD, DDRAM_WE} = '0;

assign VGA_SL = 0;
assign VGA_F1 = 0;
assign VGA_SCALER  = 0;
assign VGA_DISABLE = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;

wire signed [15:0] audio;
assign AUDIO_S = 1;
assign AUDIO_L = audio;
assign AUDIO_R = audio;
assign AUDIO_MIX = 0;

assign LED_DISK = 0;
assign LED_POWER = 0;
assign BUTTONS = 0;

//////////////////////////////////////////////////////////////////

`include "build_id.v"
localparam CONF_STR = {
	"SpeakNSpell;;",
	"-,Il Grillo Parlante;",
	"F1,BINVSM,Load Grillo or VSM;",
	"O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"O[2],Display,Normal,All segments;",
	"O[3],Speech filter,MAME,TI patent;",
	"-;",
	"R[0],Reset and close OSD;",
	"J1,Premi,Cancella,Controllo,Via;",
	"jn,A,B,X,Y;",
	"V,v",`BUILD_DATE
};

wire clk_sys;
wire locked;
pll pll (
	.refclk(CLK_50M),
	.rst(1'b0),
	.outclk_0(clk_sys),
	.locked(locked)
);

wire forced_scandoubler;
wire   [1:0] buttons;
wire [127:0] status;
wire  [10:0] ps2_key;
wire [31:0] joystick;
wire [5:0] focus;
wire [39:0] pressed;
wire ioctl_download, ioctl_wr;
wire [15:0] ioctl_index;
wire [26:0] ioctl_addr;
wire [7:0] ioctl_dout;

hps_io #(.CONF_STR(CONF_STR)) hps_io (
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),
	.EXT_BUS(),
	.gamma_bus(),
	.forced_scandoubler(forced_scandoubler),
	.buttons(buttons),
	.status(status),
	.status_menumask(16'd0),
	.ps2_key(ps2_key), .joystick_0(joystick),
	.ioctl_download(ioctl_download), .ioctl_wr(ioctl_wr),
	.ioctl_index(ioctl_index), .ioctl_addr(ioctl_addr), .ioctl_dout(ioctl_dout),
	.ioctl_wait(1'b0)
);

wire [1:0] ar = status[122:121];
assign VIDEO_ARX = (!ar) ? 13'd4 : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? 13'd3 : 13'd0;
assign CLK_VIDEO = clk_sys;

wire reset = RESET | ~locked | status[0] | buttons[1];
wire [143:0] digits;
grillo grillo (
	.clk(clk_sys), .reset(reset), .ps2_key(ps2_key),
	.patent_filter(status[3]),
	.pad(joystick[7:0]), .focus(focus), .pressed(pressed),
	.download(ioctl_download && ioctl_index[7:0] == 1),
	.wr(ioctl_wr), .addr(ioctl_addr), .data(ioctl_dout),
	.digits(digits), .powered(LED_USER), .audio(audio)
);

vfd_video video (
	.clk(clk_sys), .scandouble(forced_scandoubler),
	.focus(focus), .pressed(pressed),
	.digits(status[2] ? {144{1'b1}} : digits),
	.ce_pix(CE_PIXEL), .hs(VGA_HS), .vs(VGA_VS), .de(VGA_DE),
	.rgb({VGA_R, VGA_G, VGA_B})
);

endmodule
