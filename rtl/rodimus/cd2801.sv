//  SPDX-License-Identifier: BSD-3-Clause
//  Copyright (C) 2026 Rodimus
//  Port of MAME src/devices/sound/tms5110.cpp (license:BSD-3-Clause, copyright-holders: Frank Palazzolo,
//  Jarek Burczynski, Aaron Giles, Jonathan Gevaryahu, Couriersud)

//  Adapted for CD2801 and TMC0281 with bidirectional CTL and TMS6100 transactions.
//  Coefficients from MAME tms5110r.hxx (BSD-3-Clause, Frank Palazzolo,
//  Couriersud, Jonathan Gevaryahu). See LICENSE in this directory.

module cd2801 #(parameter BIT_WAIT = 4)
(
    input                    clk,
    input                    reset,
    input                    ce_sample,
    input                    tmc0281,
    input              [3:0] ctl,
    input                    pdc,
    output reg               m0,
    output reg               m1,
    output reg         [3:0] rom_add,
    output             [3:0] ctl_out,
    input                    data_bit,
    output                   busy,
    output                   talk_status,
    output reg signed [15:0] sample,
    output reg signed [15:0] patent_sample
);

function automatic [7:0] energy_tab(input [3:0] i);
    if (tmc0281) case (i)
        0: energy_tab = 0;  1: energy_tab = 0;  2: energy_tab = 1;  3: energy_tab = 1;
        4: energy_tab = 2;  5: energy_tab = 3;  6: energy_tab = 5;  7: energy_tab = 7;
        8: energy_tab = 10;  9: energy_tab = 15;  10: energy_tab = 21;  11: energy_tab = 30;
        12: energy_tab = 43;  13: energy_tab = 61;  14: energy_tab = 86;  default: energy_tab = 0;
    endcase
    else case (i)
        0: energy_tab = 0;   1: energy_tab = 1;   2: energy_tab = 2;   3: energy_tab = 3;
        4: energy_tab = 4;   5: energy_tab = 6;   6: energy_tab = 8;   7: energy_tab = 11;
        8: energy_tab = 16;  9: energy_tab = 23;  10: energy_tab = 33; 11: energy_tab = 47;
        12: energy_tab = 63; 13: energy_tab = 85; 14: energy_tab = 114; default: energy_tab = 0;
    endcase
endfunction

function automatic [7:0] pitch_tab(input [4:0] i);
    case (i)
        0: pitch_tab = 0;    1: pitch_tab = 41;   2: pitch_tab = 43;   3: pitch_tab = 45;
        4: pitch_tab = 47;   5: pitch_tab = 49;   6: pitch_tab = 51;   7: pitch_tab = 53;
        8: pitch_tab = 55;   9: pitch_tab = 58;   10: pitch_tab = 60;  11: pitch_tab = 63;
        12: pitch_tab = 66;  13: pitch_tab = 70;  14: pitch_tab = 73;  15: pitch_tab = 76;
        16: pitch_tab = 79;  17: pitch_tab = 83;  18: pitch_tab = 87;  19: pitch_tab = 90;
        20: pitch_tab = 94;  21: pitch_tab = 99;  22: pitch_tab = 103;  23: pitch_tab = 107;
        24: pitch_tab = 112;  25: pitch_tab = 118;  26: pitch_tab = 123; 27: pitch_tab = 129;
        28: pitch_tab = 134; 29: pitch_tab = 140; 30: pitch_tab = 147; default: pitch_tab = 153;
    endcase
endfunction

function automatic signed [9:0] k_tab(input [3:0] k, input [4:0] i);
    if (tmc0281) case (k)
    0: case (i)
        0: k_tab = -501;  1: k_tab = -497;  2: k_tab = -493;  3: k_tab = -488;
        4: k_tab = -480;  5: k_tab = -471;  6: k_tab = -460;  7: k_tab = -446;
        8: k_tab = -427;  9: k_tab = -405;  10: k_tab = -378;  11: k_tab = -344;
        12: k_tab = -305;  13: k_tab = -259;  14: k_tab = -206;  15: k_tab = -148;
        16: k_tab = -86;  17: k_tab = -21;  18: k_tab = 45;  19: k_tab = 110;
        20: k_tab = 171;  21: k_tab = 227;  22: k_tab = 277;  23: k_tab = 320;
        24: k_tab = 357;  25: k_tab = 388;  26: k_tab = 413;  27: k_tab = 434;
        28: k_tab = 451;  29: k_tab = 464;  30: k_tab = 474;  default: k_tab = 498;
       endcase
    1: case (i)
        0: k_tab = -349;  1: k_tab = -328;  2: k_tab = -305;  3: k_tab = -280;
        4: k_tab = -252;  5: k_tab = -223;  6: k_tab = -192;  7: k_tab = -158;
        8: k_tab = -124;  9: k_tab = -88;  10: k_tab = -51;  11: k_tab = -14;
        12: k_tab = 23;  13: k_tab = 60;  14: k_tab = 97;  15: k_tab = 133;
        16: k_tab = 167;  17: k_tab = 199;  18: k_tab = 230;  19: k_tab = 259;
        20: k_tab = 286;  21: k_tab = 310;  22: k_tab = 333;  23: k_tab = 354;
        24: k_tab = 372;  25: k_tab = 389;  26: k_tab = 404;  27: k_tab = 417;
        28: k_tab = 429;  29: k_tab = 439;  30: k_tab = 449;  default: k_tab = 506;
       endcase
    2: case (i[3:0])
        0: k_tab = -397;  1: k_tab = -365;  2: k_tab = -327;  3: k_tab = -282;
        4: k_tab = -229;  5: k_tab = -170;  6: k_tab = -104;  7: k_tab = -36;
        8: k_tab = 35;  9: k_tab = 104;  10: k_tab = 169;  11: k_tab = 228;
        12: k_tab = 281;  13: k_tab = 326;  14: k_tab = 364;  default: k_tab = 396;
       endcase
    3: case (i[3:0])
        0: k_tab = -369;  1: k_tab = -334;  2: k_tab = -293;  3: k_tab = -245;
        4: k_tab = -191;  5: k_tab = -131;  6: k_tab = -67;  7: k_tab = -1;
        8: k_tab = 64;  9: k_tab = 128;  10: k_tab = 188;  11: k_tab = 243;
        12: k_tab = 291;  13: k_tab = 332;  14: k_tab = 367;  default: k_tab = 397;
       endcase
    4: case (i[3:0])
        0: k_tab = -319;  1: k_tab = -286;  2: k_tab = -250;  3: k_tab = -211;
        4: k_tab = -168;  5: k_tab = -122;  6: k_tab = -74;  7: k_tab = -25;
        8: k_tab = 24;  9: k_tab = 73;  10: k_tab = 121;  11: k_tab = 167;
        12: k_tab = 210;  13: k_tab = 249;  14: k_tab = 285;  default: k_tab = 318;
       endcase
    5: case (i[3:0])
        0: k_tab = -290;  1: k_tab = -252;  2: k_tab = -209;  3: k_tab = -163;
        4: k_tab = -114;  5: k_tab = -62;  6: k_tab = -9;  7: k_tab = 44;
        8: k_tab = 97;  9: k_tab = 147;  10: k_tab = 194;  11: k_tab = 238;
        12: k_tab = 278;  13: k_tab = 313;  14: k_tab = 344;  default: k_tab = 371;
       endcase
    6: case (i[3:0])
        0: k_tab = -291;  1: k_tab = -256;  2: k_tab = -216;  3: k_tab = -174;
        4: k_tab = -128;  5: k_tab = -80;  6: k_tab = -31;  7: k_tab = 19;
        8: k_tab = 69;  9: k_tab = 117;  10: k_tab = 163;  11: k_tab = 206;
        12: k_tab = 246;  13: k_tab = 283;  14: k_tab = 316;  default: k_tab = 345;
       endcase
    7: case (i[2:0])
        0: k_tab = -218;  1: k_tab = -133;  2: k_tab = -38;  3: k_tab = 59;
        4: k_tab = 152;  5: k_tab = 235;  6: k_tab = 305;  default: k_tab = 361;
       endcase
    8: case (i[2:0])
        0: k_tab = -226;  1: k_tab = -157;  2: k_tab = -82;  3: k_tab = -3;
        4: k_tab = 76;  5: k_tab = 151;  6: k_tab = 220;  default: k_tab = 280;
       endcase
    default: case (i[2:0])
        0: k_tab = -179;  1: k_tab = -122;  2: k_tab = -61;  3: k_tab = 1;
        4: k_tab = 62;  5: k_tab = 123;  6: k_tab = 179;  default: k_tab = 231;
       endcase
    endcase
    else case (k)
    0: case (i)
        0: k_tab = -501;  1: k_tab = -498;  2: k_tab = -495;  3: k_tab = -490;
        4: k_tab = -485;  5: k_tab = -478;  6: k_tab = -469;  7: k_tab = -459;
        8: k_tab = -446;  9: k_tab = -431;  10: k_tab = -412; 11: k_tab = -389;
        12: k_tab = -362; 13: k_tab = -331; 14: k_tab = -295; 15: k_tab = -253;
        16: k_tab = -207; 17: k_tab = -156; 18: k_tab = -102; 19: k_tab = -45;
        20: k_tab = 13; 21: k_tab = 70; 22: k_tab = 126;  23: k_tab = 179;
        24: k_tab = 228;   25: k_tab = 272;  26: k_tab = 311;  27: k_tab = 345;
        28: k_tab = 374;  29: k_tab = 399;  30: k_tab = 420;  default: k_tab = 437;
       endcase
    1: case (i)
        0: k_tab = -376;  1: k_tab = -357;  2: k_tab = -335;  3: k_tab = -312;
        4: k_tab = -286;  5: k_tab = -258;  6: k_tab = -227;  7: k_tab = -195;
        8: k_tab = -161;   9: k_tab = -124;   10: k_tab = -87;   11: k_tab = -49;
        12: k_tab = -10;  13: k_tab = 29;  14: k_tab = 68;  15: k_tab = 106;
        16: k_tab = 143;  17: k_tab = 178;  18: k_tab = 212;  19: k_tab = 243;
        20: k_tab = 272;  21: k_tab = 299;  22: k_tab = 324;  23: k_tab = 346;
        24: k_tab = 366;  25: k_tab = 384;  26: k_tab = 400;  27: k_tab = 414;
        28: k_tab = 427;  29: k_tab = 438;  30: k_tab = 448;  default: k_tab = 506;
       endcase
    2: case (i[3:0])
        0: k_tab = -407;  1: k_tab = -381;  2: k_tab = -349;  3: k_tab = -311;
        4: k_tab = -268;  5: k_tab = -218;  6: k_tab = -162;  7: k_tab = -102;
        8: k_tab = -39;    9: k_tab = 25;    10: k_tab = 89;   11: k_tab = 149;
        12: k_tab = 206;  13: k_tab = 257;  14: k_tab = 302;  default: k_tab = 341;
       endcase
    3: case (i[3:0])
        0: k_tab = -290;  1: k_tab = -252;  2: k_tab = -209;  3: k_tab = -163;
        4: k_tab = -114;  5: k_tab = -62;   6: k_tab = -9;     7: k_tab = 44;
        8: k_tab = 97;   9: k_tab = 147;   10: k_tab = 194;  11: k_tab = 238;
        12: k_tab = 278;  13: k_tab = 313;  14: k_tab = 344;  default: k_tab = 371;
       endcase
    4: case (i[3:0])
        0: k_tab = -318;  1: k_tab = -283;  2: k_tab = -245;  3: k_tab = -202;
        4: k_tab = -156;  5: k_tab = -107;   6: k_tab = -56;   7: k_tab = -3;
        8: k_tab = 49;    9: k_tab = 101;    10: k_tab = 150;  11: k_tab = 196;
        12: k_tab = 239;  13: k_tab = 278;  14: k_tab = 313;  default: k_tab = 344;
       endcase
    5: case (i[3:0])
        0: k_tab = -193;  1: k_tab = -152;  2: k_tab = -109;  3: k_tab = -65;
        4: k_tab = -20;   5: k_tab = 26;   6: k_tab = 71;    7: k_tab = 115;
        8: k_tab = 158;    9: k_tab = 198;   10: k_tab = 235;  11: k_tab = 270;
        12: k_tab = 301;  13: k_tab = 330;  14: k_tab = 355;  default: k_tab = 377;
       endcase
    6: case (i[3:0])
        0: k_tab = -254;  1: k_tab = -218;  2: k_tab = -180;  3: k_tab = -140;
        4: k_tab = -97;  5: k_tab = -53;   6: k_tab = -8;   7: k_tab = 36;
        8: k_tab = 81;    9: k_tab = 124;   10: k_tab = 165;  11: k_tab = 204;
        12: k_tab = 240;  13: k_tab = 274;  14: k_tab = 304;  default: k_tab = 332;
       endcase
    7: case (i[2:0])
        0: k_tab = -205;  1: k_tab = -112;  2: k_tab = -10;   3: k_tab = 92;
        4: k_tab = 187;   5: k_tab = 269;   6: k_tab = 336;   default: k_tab = 387;
       endcase
    8: case (i[2:0])
        0: k_tab = -249;  1: k_tab = -183;  2: k_tab = -110;   3: k_tab = -32;
        4: k_tab = 48;    5: k_tab = 126;   6: k_tab = 198;   default: k_tab = 261;
       endcase
    default: case (i[2:0])
        0: k_tab = -190;  1: k_tab = -133;  2: k_tab = -73;   3: k_tab = -10;
        4: k_tab = 53;    5: k_tab = 115;   6: k_tab = 173;   default: k_tab = 227;
       endcase
    endcase
endfunction

function automatic signed [7:0] chirp_tab(input [5:0] i);
    if (tmc0281) case (i)
        0: chirp_tab = 8'h00;  1: chirp_tab = 8'h2a;  2: chirp_tab = 8'hd4;  3: chirp_tab = 8'h32;
        4: chirp_tab = 8'hb2;  5: chirp_tab = 8'h12;  6: chirp_tab = 8'h25;  7: chirp_tab = 8'h14;
        8: chirp_tab = 8'h02;  9: chirp_tab = 8'he1;  10: chirp_tab = 8'hc5;  11: chirp_tab = 8'h02;
        12: chirp_tab = 8'h5f;  13: chirp_tab = 8'h5a;  14: chirp_tab = 8'h05;  15: chirp_tab = 8'h0f;
        16: chirp_tab = 8'h26;  17: chirp_tab = 8'hfc;  18: chirp_tab = 8'ha5;  19: chirp_tab = 8'ha5;
        20: chirp_tab = 8'hd6;  21: chirp_tab = 8'hdd;  22: chirp_tab = 8'hdc;  23: chirp_tab = 8'hfc;
        24: chirp_tab = 8'h25;  25: chirp_tab = 8'h2b;  26: chirp_tab = 8'h22;  27: chirp_tab = 8'h21;
        28: chirp_tab = 8'h0f;  29: chirp_tab = 8'hff;  30: chirp_tab = 8'hf8;  31: chirp_tab = 8'hee;
        32: chirp_tab = 8'hed;  33: chirp_tab = 8'hef;  34: chirp_tab = 8'hf7;  35: chirp_tab = 8'hf6;
        36: chirp_tab = 8'hfa;  37: chirp_tab = 8'h00;  38: chirp_tab = 8'h03;  39: chirp_tab = 8'h02;
        40: chirp_tab = 8'h01;  default: chirp_tab = 8'h00;
    endcase
    else case (i)
        0: chirp_tab = 8'h00;  1: chirp_tab = 8'h2b;  2: chirp_tab = 8'hd4;  3: chirp_tab = 8'h33;
        4: chirp_tab = 8'hb3;  5: chirp_tab = 8'h12;  6: chirp_tab = 8'h25;  7: chirp_tab = 8'h14;
        8: chirp_tab = 8'h02;  9: chirp_tab = 8'he2;  10: chirp_tab = 8'hc6; 11: chirp_tab = 8'h03;
        12: chirp_tab = 8'h60; 13: chirp_tab = 8'h5b; 14: chirp_tab = 8'h05; 15: chirp_tab = 8'h0f;
        16: chirp_tab = 8'h26; 17: chirp_tab = 8'hfc; 18: chirp_tab = 8'ha6; 19: chirp_tab = 8'ha5;
        20: chirp_tab = 8'hd6; 21: chirp_tab = 8'hdd; 22: chirp_tab = 8'hdd; 23: chirp_tab = 8'hfd;
        24: chirp_tab = 8'h25; 25: chirp_tab = 8'h2b; 26: chirp_tab = 8'h23; 27: chirp_tab = 8'h22;
        28: chirp_tab = 8'h0f; 29: chirp_tab = 8'hff; 30: chirp_tab = 8'hf8; 31: chirp_tab = 8'hef;
        32: chirp_tab = 8'hed; 33: chirp_tab = 8'hef; 34: chirp_tab = 8'hf7; 35: chirp_tab = 8'hf7;
        36: chirp_tab = 8'hfa; 37: chirp_tab = 8'h01; 38: chirp_tab = 8'h04; 39: chirp_tab = 8'h03;
        40: chirp_tab = 8'h01; default: chirp_tab = 8'h00;
    endcase
endfunction

function automatic [1:0] interp_shift(input [2:0] ip);
    case (ip)
        0: interp_shift = 0; 1, 2, 3: interp_shift = 3; 4, 5: interp_shift = 2; default: interp_shift = 1;
    endcase
endfunction

function automatic [3:0] field_bits(input [3:0] f);
    case (f)
        0: field_bits = 4; 1: field_bits = 1; 2, 3, 4: field_bits = 5;
        5, 6, 7, 8, 9: field_bits = 4; default: field_bits = 3;
    endcase
endfunction

function automatic [12:0] rng_step20(input [12:0] r);
    reg [12:0] t;
    integer n;
    begin
        t = r;
        for (n = 0; n < 20; n = n + 1) t = {t[11:0], t[12] ^ t[3] ^ t[2] ^ t[0]};
        rng_step20 = t;
    end
endfunction

localparam CMD_RESET = 3'd0, CMD_LOAD_ADDRESS = 3'd1, CMD_OUTPUT = 3'd2, CMD_SPKSLOW = 3'd3,
           CMD_READ_BIT = 3'd4, CMD_SPEAK = 3'd5, CMD_READ_BRANCH = 3'd6, CMD_TEST_TALK = 3'd7;

localparam CTL_INPUT = 3'd0, CTL_TTALK = 3'd1, CTL_NEXT_TTALK = 3'd2, CTL_OUTPUT = 3'd3, CTL_NEXT_OUTPUT = 3'd4;

reg        SPEN, TALK, TALKD;
reg  [2:0] ctl_state;
reg        next_is_address, schedule_dummy_read;
reg  [3:0] ctl_buffer;
reg  [3:0] cmd_ctl;

reg        OLDE, OLDP;
reg  [3:0] new_e;
reg  [4:0] new_p;
(* ramstyle = "logic" *) reg [4:0] new_k [0:9];

reg  [7:0] cur_e, cur_p, prev_e;
(* ramstyle = "logic" *) reg signed [9:0] cur_k [0:9];

reg  [1:0] subcycle;
reg        subc_reload;
reg  [3:0] PC;
reg  [2:0] IP;
reg        inhibit, uv_zpar, zpar, pitch_zero;
reg  [8:0] pitch_count;

(* ramstyle = "logic" *) reg signed [14:0] u [0:9];
(* ramstyle = "logic" *) reg signed [14:0] x [0:9];
reg  [12:0] RNG;
reg signed [7:0] excitation;

assign talk_status = SPEN | TALKD;
assign ctl_out = ctl_state == CTL_TTALK ? {3'b0, talk_status} :
                 ctl_state == CTL_OUTPUT ? ctl_buffer : ctl;

wire new_stop     = new_e == 4'd15;
wire new_silence  = new_e == 4'd0;
wire new_unvoiced = new_p == 5'd0;

reg signed [9:0]  mm_a;
reg signed [14:0] mm_b;
wire signed [24:0] mm_prod = mm_a * mm_b;
wire signed [14:0] mm_res  = mm_prod[23:9];

localparam S_IDLE = 4'd0, S_START = 4'd1, S_BIT = 4'd2, S_BITWAIT = 4'd3, S_PARSED = 4'd4, S_INTERP = 4'd5,
           S_EXC = 4'd6, S_LAT_OP = 4'd7, S_LAT_ACC = 4'd8, S_OUT = 4'd9, S_CMD = 4'd10, S_CMD_WAIT = 4'd11;

reg  [3:0] st;
reg        sample_pend, cmd_pend, pdc_d;
reg  [3:0] field, nbits;
reg  [3:0] acc;
reg        rep;
reg  [3:0] wait_cnt;
reg        bit_for_cmd;
reg        discard_bit;
reg  [4:0] lstep;
reg signed [14:0] uacc;

// Both paths consume the same excitation, energy and interpolated
// coefficients. Their histories remain independent across OSD changes.
wire [99:0] filter_k;
genvar tap;
generate
    for (tap = 0; tap < 10; tap = tap+1) begin : pack_k
        assign filter_k[10*tap +: 10] = cur_k[tap];
    end
endgenerate
wire signed [13:0] patent_y;
wire reset_filter = reset || (st == S_CMD_WAIT && cmd_ctl[3:1] == CMD_RESET);
cd2801_lattice lattice (
    .clk(clk), .reset(reset_filter), .start(st == S_LAT_OP && lstep == 0),
    .energy(prev_e), .excitation(excitation), .coefficients(filter_k),
    .result(patent_y)
);

assign busy = (st != S_IDLE) | sample_pend | cmd_pend;

// Only interpolation slots 2..11 address the ten reflection coefficients.
wire [3:0] kpc = (PC >= 2 && PC <= 11) ? PC - 4'd2 : 4'd0;

wire        [4:0]  k_idx   = new_k[kpc];
wire signed [9:0]  tgt_k   = k_tab(kpc, k_idx);
wire               inh_st  = inhibit & (IP != 3'd0);
wire [1:0]         sh      = interp_shift(IP);
wire signed [10:0] d_e     = inh_st ? 11'sd0 : ($signed({3'b0, energy_tab(new_e)}) - $signed({3'b0, cur_e}));
wire signed [10:0] d_p     = inh_st ? 11'sd0 : ($signed({3'b0, pitch_tab(new_p)}) - $signed({3'b0, cur_p}));
wire signed [10:0] d_k     = inh_st ? 11'sd0 : (tgt_k - cur_k[kpc]);
wire signed [10:0] n_e     = $signed({3'b0, cur_e}) + (d_e >>> sh);
wire signed [10:0] n_p     = $signed({3'b0, cur_p}) + (d_p >>> sh);
wire signed [10:0] n_k     = cur_k[kpc] + (d_k >>> sh);

function automatic signed [15:0] clip_analog(input signed [14:0] s);
    reg signed [11:0] c;
    begin
        c = (s > 15'sd2047) ? 12'sd2047 : (s < -15'sd2048) ? -12'sd2048 : s[11:0];
        clip_analog = {c[11:4], c[10:4], c[10]};
    end
endfunction

task automatic chip_reset;
    integer n;
    begin
        SPEN <= 0; TALK <= 0; TALKD <= 0;
        RNG <= 13'h1FFF; ctl_buffer <= 0;
        new_e <= 0; cur_e <= 0; prev_e <= 0; new_p <= 0; cur_p <= 0;
        zpar <= 0; uv_zpar <= 0;
        for (n = 0; n < 10; n = n + 1) begin new_k[n] <= 0; cur_k[n] <= 0; u[n] <= 0; x[n] <= 0; end
        inhibit <= 1; subcycle <= 0; pitch_count <= 0; pitch_zero <= 0; PC <= 0;
        subc_reload <= 1; OLDE <= 1; OLDP <= 1; IP <= 0;
        schedule_dummy_read <= 0; next_is_address <= 0;
    end
endtask

task automatic start_speak(input slow);
    begin
        SPEN <= 1; TALK <= 1;
        zpar <= 1; uv_zpar <= 1; OLDE <= 1; OLDP <= 1;
        subc_reload <= ~slow;
    end
endtask

task automatic advance_counters(input talking);
    reg pz_now;
    begin
        pz_now = pitch_zero | (talking && subcycle + 2'd1 == 2'd2 && PC == 4'd12 && IP == 3'd7 && inhibit);
        if (subcycle + 2'd1 == 2'd2 && PC == 4'd12) begin
            if (talking && IP == 3'd7 && inhibit) pitch_zero <= 1;
            if (IP == 3'd7) begin
                if (talking) begin OLDE <= new_silence; OLDP <= new_unvoiced; end
                TALKD <= TALK;
                if (!TALK && SPEN) TALK <= 1;
            end
            subcycle <= {1'b0, subc_reload};
            PC <= 0;
            IP <= IP + 3'd1;
        end else if (subcycle + 2'd1 == 2'd3) begin
            subcycle <= {1'b0, subc_reload};
            PC <= PC + 4'd1;
        end else
            subcycle <= subcycle + 2'd1;
        if (talking) begin
            if (({1'b0, pitch_count} + 10'd1 >= {2'b0, cur_p}) || pz_now) pitch_count <= 0;
            else pitch_count <= pitch_count + 9'd1;
        end
    end
endtask

always_ff @(posedge clk) begin
    m0 <= 0;
    m1 <= 0;
    pdc_d <= pdc;

    if (reset) begin
        chip_reset();
        ctl_state <= CTL_INPUT;
        st <= S_IDLE; sample_pend <= 0; cmd_pend <= 0; pdc_d <= 0;
        sample <= -16'sd1;
        patent_sample <= -16'sd1;
    end else case (st)

    S_IDLE:
        if (sample_pend) begin
            sample_pend <= 0;
            st <= S_START;
        end else if (cmd_pend) begin
            cmd_pend <= 0;
            st <= S_CMD;
        end

    S_START:
        if (!TALKD) begin
            advance_counters(0);
            sample <= -16'sd1;
            patent_sample <= -16'sd1;
            st <= S_IDLE;
        end else if (IP == 3'd0 && PC == 4'd12 && subcycle == 2'd1) begin
            zpar <= 0; uv_zpar <= 0;
            field <= 0; nbits <= 4'd4; acc <= 0; bit_for_cmd <= 0;
            st <= S_BIT;
        end else
            st <= S_INTERP;

    S_BIT: begin
        m0 <= 1;
        wait_cnt <= BIT_WAIT[3:0];
        st <= S_BITWAIT;
    end

    S_BITWAIT:
        if (wait_cnt != 0) wait_cnt <= wait_cnt - 4'd1;
        else if (bit_for_cmd) begin
            if (!discard_bit) ctl_buffer <= {data_bit, ctl_buffer[3:1]};
            st <= S_CMD_WAIT;
        end else begin
            acc <= {acc[2:0], data_bit};
            if (nbits != 4'd1) begin
                nbits <= nbits - 4'd1;
                st <= S_BIT;
            end else begin
                case (field)
                    4'd0: new_e <= {acc[2:0], data_bit};
                    4'd1: rep   <= data_bit;
                    4'd2: new_p <= {acc[3:0], data_bit};
                    default: new_k[field - 4'd3] <= {acc[3:0], data_bit};
                endcase
                acc <= 0;
                if ((field == 4'd0 && ({acc[2:0], data_bit} == 4'd0 || {acc[2:0], data_bit} == 4'd15)) ||
                    (field == 4'd2 && rep) || (field == 4'd6 && new_p == 5'd0) || field == 4'd12)
                    st <= S_PARSED;
                else begin
                    field <= field + 4'd1;
                    nbits <= field_bits(field + 4'd1);
                    st <= S_BIT;
                end
                if (field == 4'd2) uv_zpar <= ({acc[3:0], data_bit} == 5'd0);
            end
        end

    S_PARSED: begin
        if (new_stop) begin TALK <= 0; SPEN <= 0; end
        inhibit <= (!OLDP && new_unvoiced) || (OLDP && !new_unvoiced) || (OLDE && !new_silence);
        st <= S_EXC;
    end

    S_INTERP: begin
        if (subcycle == 2'd2) begin
            case (PC)
                4'd0: begin
                    if (IP == 3'd0) pitch_zero <= 0;
                    cur_e <= zpar ? 8'd0 : n_e[7:0];
                end
                4'd1: cur_p <= zpar ? 8'd0 : n_p[7:0];
                4'd2, 4'd3, 4'd4, 4'd5, 4'd6, 4'd7, 4'd8, 4'd9, 4'd10, 4'd11:
                    cur_k[kpc] <= ((kpc < 4'd4) ? zpar : uv_zpar) ? 10'sd0 : n_k[9:0];
                default: ;
            endcase
        end
        st <= S_EXC;
    end

    S_EXC: begin
        if (OLDP) excitation <= RNG[0] ? -8'sd64 : 8'sd64;
        else      excitation <= (pitch_count >= 9'd51) ? chirp_tab(6'd51) : chirp_tab(pitch_count[5:0]);
        RNG <= rng_step20(RNG);
        lstep <= 0;
        st <= S_LAT_OP;
    end

    S_LAT_OP: begin
        if (lstep == 0) begin
            mm_a <= $signed({2'b00, prev_e});
            mm_b <= {{1{excitation[7]}}, excitation, 6'd0};
        end else if (lstep <= 10) begin
            mm_a <= cur_k[10 - lstep];
            mm_b <= x[10 - lstep];
        end else begin
            mm_a <= cur_k[19 - lstep];
            mm_b <= u[19 - lstep];
        end
        st <= S_LAT_ACC;
    end

    S_LAT_ACC: begin
        if (lstep == 0)
            uacc <= mm_res;
        else if (lstep <= 10) begin
            uacc <= uacc - mm_res;
            u[10 - lstep] <= uacc - mm_res;
        end else
            x[20 - lstep] <= x[19 - lstep] + mm_res;
        if (lstep == 19) st <= S_OUT;
        else begin
            lstep <= lstep + 5'd1;
            st <= S_LAT_OP;
        end
    end

    S_OUT: begin
        x[0] <= u[0];
        prev_e <= cur_e;
        sample <= clip_analog(u[0]);
        patent_sample <= clip_analog({patent_y[13],patent_y});
        advance_counters(1);
        st <= S_IDLE;
    end

    S_CMD: begin
        st <= S_IDLE;
        case (ctl_state)
            CTL_NEXT_TTALK:  ctl_state <= CTL_TTALK;
            CTL_TTALK:       ctl_state <= CTL_INPUT;
            CTL_NEXT_OUTPUT: ctl_state <= CTL_OUTPUT;
            CTL_OUTPUT:      ctl_state <= CTL_INPUT;
            default:
                if (next_is_address) begin
                    m1 <= 1;
                    rom_add <= cmd_ctl;
                    next_is_address <= 0;
                    schedule_dummy_read <= 1;
                end else case (cmd_ctl[3:1])
                    CMD_RESET, CMD_SPEAK, CMD_SPKSLOW:
                        if (schedule_dummy_read) begin
                            schedule_dummy_read <= 0;
                            bit_for_cmd <= 1; discard_bit <= 1;
                            st <= S_BIT;
                        end else
                            st <= S_CMD_WAIT;
                    CMD_LOAD_ADDRESS: next_is_address <= 1;
                    CMD_OUTPUT:       ctl_state <= CTL_NEXT_OUTPUT;
                    CMD_READ_BIT: begin
                        bit_for_cmd <= 1;
                        discard_bit <= schedule_dummy_read;
                        schedule_dummy_read <= 0;
                        st <= S_BIT;
                    end
                    CMD_READ_BRANCH: begin
                        schedule_dummy_read <= 0;
                        m0 <= 1;
                        m1 <= 1;
                    end
                    CMD_TEST_TALK:    ctl_state <= CTL_NEXT_TTALK;
                endcase
        endcase
    end

    S_CMD_WAIT: begin
        st <= S_IDLE;
        bit_for_cmd <= 0;
        case (cmd_ctl[3:1])
            CMD_RESET:   chip_reset();
            CMD_SPEAK:   start_speak(0);
            CMD_SPKSLOW: start_speak(1);
            default: ;
        endcase
    end

    default: st <= S_IDLE;
    endcase

    if (!reset) begin
        if (ce_sample) sample_pend <= 1;
        if (pdc_d && !pdc) begin cmd_pend <= 1; cmd_ctl <= ctl; end
    end
end

endmodule
