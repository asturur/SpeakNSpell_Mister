// SPDX-License-Identifier: BSD-3-Clause
// CD2801 and TMC0281 tables adapted from Rodimus and MAME.
// Copyright and license terms follow the package.

package tms51xx_pkg;

typedef enum logic [1:0] {
    TMC0281,
    TMC0281D,
    CD2801
} chip_t;

// TMC0281D shares the CD2801 energy scale and the TMC0281 K and chirp tables.
function automatic [7:0] energy_tab(input chip_t chip, input [3:0] i);
    if (chip == TMC0281) case (i)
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

function automatic signed [9:0] k_tab(input chip_t chip, input [3:0] k, input [4:0] i);
    // TI GB 2,076,205 Table VI. K2[21] follows US 4,331,836 Table VI.
    if (chip == TMC0281 || chip == TMC0281D) case (k)
    0: case (i)
        0: k_tab = -501;  1: k_tab = -497;  2: k_tab = -493;  3: k_tab = -488;
        4: k_tab = -480;  5: k_tab = -471;  6: k_tab = -460;  7: k_tab = -446;
        8: k_tab = -427;  9: k_tab = -405;  10: k_tab = -378;  11: k_tab = -344;
        12: k_tab = -305;  13: k_tab = -259;  14: k_tab = -206;  15: k_tab = -148;
        16: k_tab = -86;  17: k_tab = -21;  18: k_tab = 45;  19: k_tab = 110;
        20: k_tab = 171;  21: k_tab = 227;  22: k_tab = 277;  23: k_tab = 320;
        24: k_tab = 357;  25: k_tab = 388;  26: k_tab = 413;  27: k_tab = 434;
        28: k_tab = 451;  29: k_tab = 464;  30: k_tab = 474;  default: k_tab = 482;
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
        12: k_tab = 246;  13: k_tab = 280;  14: k_tab = 316;  default: k_tab = 345;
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
        // TI US 4,403,965 Table III, code 03 gives K9 = 3ED.
        0: k_tab = -249;  1: k_tab = -183;  2: k_tab = -110;   3: k_tab = -19;
        4: k_tab = 48;    5: k_tab = 126;   6: k_tab = 198;   default: k_tab = 261;
       endcase
    default: case (i[2:0])
        0: k_tab = -190;  1: k_tab = -133;  2: k_tab = -73;   3: k_tab = -10;
        4: k_tab = 53;    5: k_tab = 115;   6: k_tab = 173;   default: k_tab = 227;
       endcase
    endcase
endfunction

function automatic signed [7:0] chirp_tab(input chip_t chip, input [5:0] i);
    if (chip == TMC0281 || chip == TMC0281D) case (i)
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

endpackage

/*
Copyright (c) 2026 Rodimus
Copyright (c) Frank Palazzolo
Copyright (c) Jarek Burczynski
Copyright (c) Aaron Giles
Copyright (c) Jonathan Gevaryahu
Copyright (c) Couriersud

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

1. Redistributions of source code must retain the above copyright
   notice, this list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright
   notice, this list of conditions and the following disclaimer in the
   documentation and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its
   contributors may be used to endorse or promote products derived from
   this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS
IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED
TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A
PARTICULAR PURPOSE ARE DISCLAIMED.  IN NO EVENT SHALL THE COPYRIGHT
HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED
TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR
PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
*/
