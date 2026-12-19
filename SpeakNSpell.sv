// SPDX-License-Identifier: GPL-3.0-or-later
// Based on the MiSTer template (GPL-2.0-or-later).
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 3 of the License, or (at your option)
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

module emu(
    `include "sys/emu_ports.vh"
);

// Unused interfaces
assign ADC_BUS  = 'Z;
assign USER_OUT = '1;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;
assign {
    SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CLK, SDRAM_CKE, SDRAM_DQML,
    SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS
} = 'Z;
assign {
    DDRAM_CLK, DDRAM_BURSTCNT, DDRAM_ADDR, DDRAM_DIN,
    DDRAM_BE, DDRAM_RD, DDRAM_WE
} = '0;

assign VGA_F1         = 0;
assign VGA_SCALER     = 0;
assign VGA_DISABLE    = 0;
assign HDMI_FREEZE    = 0;
assign HDMI_BLACKOUT  = 0;
assign HDMI_BOB_DEINT = 0;

wire signed [15:0] audio;

assign AUDIO_S   = 1;
assign AUDIO_L   = audio;
assign AUDIO_R   = audio;
assign AUDIO_MIX = 0;

assign LED_DISK  = 0;
assign LED_POWER = 0;
assign BUTTONS   = 0;

`include "build_id.v"
localparam CONF_STR = {
    "SpeakNSpell;;",
    "-,Speak & Spell / Read / Math;",
    // MiSTer sends the panel, then available ZIP members in list order.
    // The high byte of ioctl_index is the one-based member position.
    "f1,zip/cd62190,zip/cd2352,zip/tmc0351n2l,zip/cd2321,zip/tmc0351nl,zip/cd2303,zip/cd2350a,",
    "zip/cd62175,zip/cd2319,zip/tmc0352n2l,zip/cd2322,zip/tmc0352nl,zip/cd2304,zip/cd2320,",
    "zip/tmc0271h-n2l_fds,zip/tmc0271nl_dbs,zip/us4189779,zip/cd2701n2l_p,zip/cd2702an2l,",
    "zip/tms0980_common1_instr.pla,zip/tms0270_common1_micro.pla,zip/tms0270_common2_micro.pla,",
    "zip/tms0270_tmc271h_output.pla,zip/tms0270_tmc271_output.pla,zip/tms0270_cd2701_output.pla,",
    "zip/cd2394a,zip/cd2392,zip/cd2381,zip/cd2395a,zip/cd2393,zip/cd2614,zip/cd2705b-n2l,",
    "zip/cd2704b-n2l,zip/cd2708-n2l,zip/us4946391_t2074,zip/tms0270_cd2705_output.pla,",
    "zip/tms0270_cd2704_output.pla,zip/tms0270_cd2708_output.pla,zip/tms0270_cd2702_output.pla,",
    "!snspell.zip/tms0980_common1_instr.pla,!snspell.zip/tms0270_common2_micro.pla,",
    "!snspell.zip/tms0270_tmc271h_output.pla,!snspell.zip/tmc0271h-n2l_fds,",
    "!snmath.zip/tms0980_common1_instr.pla,!snmath.zip/tms0270_common1_micro.pla,",
    "!snmath.zip/tms0270_cd2704_output.pla,!snmath.zip/cd2392,!snmath.zip/cd2393;",
    "F1,PNL,Load machine;",
    "f1,!snspell.zip/snspellit/cd62190,!snspell.zip/snspellfr/cd2352,!snspell.zip/tmc0351n2l,",
    "!snspell.zip/snspelljp/cd2321,!snspell.zip/snspellp/tmc0351nl,",
    "!snspell.zip/snspelluk/cd2303,!snspell.zip/snspellub/cd2350a,",
    "!snspell.zip/snspelluka/cd62175,!snspell.zip/snspellsp/cd2319,!snspell.zip/tmc0352n2l,",
    "!snspell.zip/snspelljp/cd2322,!snspell.zip/snspellp/tmc0352nl,",
    "!snspell.zip/snspelluk/cd2304,!snspell.zip/snspellsp/cd2320,!snspell.zip/tmc0271h-n2l_fds,",
    "!snspell.zip/snspellua/tmc0271nl_dbs,!snspell.zip/snspellp/us4189779,",
    "!snspell.zip/snspellsp/cd2701n2l_p,!snspell.zip/snspellfr/cd2702an2l,",
    "!snspell.zip/tms0980_common1_instr.pla,!snspell.zip/snspellfr/tms0270_common1_micro.pla,",
    "!snspell.zip/tms0270_common2_micro.pla,!snspell.zip/tms0270_tmc271h_output.pla,",
    "!snspell.zip/snspellp/tms0270_tmc271_output.pla,",
    "!snspell.zip/snspellsp/tms0270_cd2701_output.pla;",
    "F3,PNL,Merged Spell;",
    "f1,!snread.zip/cd2394a,!snmath.zip/cd2392,!snmath.zip/snmatha/cd2381,",
    "!snread.zip/cd2395a,!snmath.zip/cd2393,!snmath.zip/snmatha/cd2614,",
    "!snread.zip/cd2705b-n2l,!snmath.zip/cd2704b-n2l,!snmath.zip/snmatha/cd2708-n2l,",
    "!snmath.zip/snmathp/us4946391_t2074,!snread.zip/tms0270_cd2705_output.pla,",
    "!snmath.zip/tms0270_cd2704_output.pla,!snmath.zip/snmatha/tms0270_cd2708_output.pla,",
    "!snmath.zip/tms0980_common1_instr.pla,!snmath.zip/tms0270_common1_micro.pla,",
    "!snread.zip/tms0980_common1_instr.pla,!snread.zip/tms0270_common1_micro.pla;",
    "F4,PNL,Merged Math / Read;",
    "F2,VSMBIN,Load module;",
    "O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
    "O[7:4],CRT H offset,0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
    "O[11:8],CRT V offset,0,+1,+2,+3,+4,+5,+6,+7,-8,-7,-6,-5,-4,-3,-2,-1;",
    "O[2],Display,Normal,All segments;",
    "-;",
    "R[0],Reset and close OSD;",
    "J1,Press,Erase,Enter,Go;",
    "jn,A,B,X,Y;",
    "V,v", `BUILD_DATE
};

wire        clk_sys;
wire [21:0] gamma_bus;
wire        locked;

pll pll(
    .refclk   ( CLK_50M ),
    .rst      ( 1'b0    ),
    .outclk_0 ( clk_sys ),
    .locked   ( locked  )
);

wire         forced_scandoubler;
wire   [1:0] buttons;
wire [127:0] status;
wire  [10:0] ps2_key;
wire  [31:0] joystick;
wire   [5:0] focus;
wire  [39:0] pressed;
wire         ioctl_download, ioctl_wr, ioctl_wait;
wire  [15:0] ioctl_index;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;

hps_io #(
    .CONF_STR ( CONF_STR )
) hps_io(
    .clk_sys            ( clk_sys            ),
    .HPS_BUS            ( HPS_BUS            ),
    .EXT_BUS            (                    ),
    .gamma_bus          ( gamma_bus          ),
    .forced_scandoubler ( forced_scandoubler ),
    .buttons            ( buttons            ),
    .status             ( status             ),
    .status_menumask    ( 16'd0              ),
    .ps2_key            ( ps2_key            ),
    .joystick_0         ( joystick           ),
    .ioctl_download     ( ioctl_download     ),
    .ioctl_wr           ( ioctl_wr           ),
    .ioctl_index        ( ioctl_index        ),
    .ioctl_addr         ( ioctl_addr         ),
    .ioctl_dout         ( ioctl_dout         ),
    .ioctl_wait         ( ioctl_wait         )
);

wire [1:0] ar = status[122:121];

assign VIDEO_ARX = (!ar) ? 13'd4 : (ar - 1'd1);
assign VIDEO_ARY = (!ar) ? 13'd3 : 13'd0;

wire         reset = RESET | ~locked | status[0] | buttons[1];
wire [143:0] digits;
wire         eight_digits, read_mode, spanish;

wire         panel_download, cart_download, download, wr;
wire   [2:0] machine;
wire  [26:0] addr;
wire   [7:0] data;

mame_loader loader(
    .clk            ( clk_sys        ),
    .ioctl_download ( ioctl_download ),
    .ioctl_wr       ( ioctl_wr       ),
    .ioctl_index    ( ioctl_index    ),
    .ioctl_addr     ( ioctl_addr     ),
    .ioctl_dout     ( ioctl_dout     ),
    .ioctl_wait     ( ioctl_wait     ),
    .panel_download ( panel_download ),
    .cart_download  ( cart_download  ),
    .download       ( download       ),
    .machine        ( machine        ),
    .wr             ( wr             ),
    .addr           ( addr           ),
    .data           ( data           )
);

grillo grillo(
    .clk            ( clk_sys        ),
    .reset          ( reset          ),
    .ps2_key        ( ps2_key        ),
    .machine        ( machine        ),
    .pad            ( joystick[7:0]  ),
    .focus          ( focus          ),
    .pressed        ( pressed        ),
    .cart_download  ( cart_download  ),
    .download       ( download       ),
    .wr             ( wr             ),
    .addr           ( addr           ),
    .data           ( data           ),
    .eight_digits   ( eight_digits   ),
    .read_mode      ( read_mode      ),
    .spanish        ( spanish        ),
    .digits         ( digits         ),
    .powered        ( LED_USER       ),
    .audio          ( audio          )
);

grillo_video video(
    .panel_download ( panel_download                          ),
    .panel_clear    ( 1'b0                                    ),
    .io_wr          ( ioctl_wr                                ),
    .io_addr        ( ioctl_addr                              ),
    .io_data        ( ioctl_dout                              ),
    .clk            ( clk_sys                                 ),
    .scandouble     ( forced_scandoubler                      ),
    .hoffset        ( status[7:4]                             ),
    .voffset        ( status[11:8]                            ),
    .gamma_bus      ( gamma_bus                               ),
    .video_clk      ( CLK_VIDEO                               ),
    .sl             ( VGA_SL                                  ),
    .focus          ( focus                                   ),
    .pressed        ( pressed                                 ),
    .eight_digits   ( eight_digits                            ),
    .read_mode      ( read_mode                               ),
    .spanish        ( spanish                                 ),
    .digits         ( status[2] ? {144{1'b1}} : digits        ),
    .ce_pix         ( CE_PIXEL                                ),
    .hs             ( VGA_HS                                  ),
    .vs             ( VGA_VS                                  ),
    .de             ( VGA_DE                                  ),
    .rgb            ( {VGA_R, VGA_G, VGA_B}                   )
);

endmodule
