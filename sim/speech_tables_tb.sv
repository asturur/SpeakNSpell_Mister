// Author: Andrea Bogazzi

// Values are transcribed in code order, in the hexadecimal notation
// of TI's tables. Keep these vectors independent of the RTL functions.
module speech_tables_tb;
import tms51xx_pkg::*;

chip_t chip;
integer i;
localparam [255:0] PITCH = {
	128'h00_29_2B_2D_2F_31_33_35_37_3A_3C_3F_42_46_49_4C,
	128'h4F_53_57_5A_5E_63_67_6B_70_76_7B_81_86_8C_93_99
};
// Interpolation counts 1 through 7, then 0.
localparam [31:0] DIVISORS = 32'h88844221;

task parameters(input [127:0] energy, input [327:0] chirp);
	integer n;
	begin
		for (n = 0; n < 16; n = n+1)
			if (energy_tab(chip, n) !== energy[127-8*n -: 8])
				$fatal(1, "energy code %h chip=%b", n, chip);
		for (n = 0; n <= 40; n = n+1)
			if (chirp_tab(chip, n) !== chirp[327-8*n -: 8])
				$fatal(1, "chirp address %d chip=%b", n, chip);
	end
endtask

task k(input integer tap, input [383:0] column);
	integer n, size;
	reg [11:0] expected;
	begin
		size = tap <= 2 ? 32 : tap <= 7 ? 16 : 8;
		for (n = 0; n < size; n = n+1) begin
			expected = column[12*(size-1-n) +: 12];
			if (chip == TMC0281 && {2'b0, k_tab(TMC0281D, tap-1, n)} !== expected)
				$fatal(1, "TMC0281D K%0d code %h expected %h", tap, n, expected);
			if ({2'b0, k_tab(chip, tap-1, n)} !== expected)
				$fatal(1, "K%0d code %h chip=%b expected %h", tap, n, chip, expected);
		end
	end
endtask

initial begin
	for (i = 0; i < 32; i = i+1)
		if (pitch_tab(i) !== PITCH[255-8*i -: 8]) $fatal(1, "pitch code %h", i);
	for (i = 1; i <= 8; i = i+1)
		if ((1 << interp_shift(i[2:0])) !== DIVISORS[32-4*i +: 4])
			$fatal(1, "interpolation count %d", i[2:0]);

	// US 4,403,965, Tables I, III and V.
	chip = CD2801;
	parameters(128'h00_01_02_03_04_06_08_0B_10_17_21_2F_3F_55_72_00, {
		128'h00_2B_D4_33_B3_12_25_14_02_E2_C6_03_60_5B_05_0F,
		128'h26_FC_A6_A5_D6_DD_DD_FD_25_2B_23_22_0F_FF_F8_EF,
		 72'hED_EF_F7_F7_FA_01_04_03_01});
	k(1, {192'h20B_20E_211_216_21B_222_22B_235_242_251_264_27B_296_2B5_2D9_303,
	      192'h331_364_39A_3D3_00D_046_07E_0B3_0E4_110_137_159_176_18F_1A4_1B5});
	k(2, {192'h288_29B_2B1_2C8_2E2_2FE_31D_33D_35F_384_3A9_3CF_3F6_01D_044_06A,
	      192'h08F_0B2_0D4_0F3_110_12B_144_15A_16E_180_190_19E_1AB_1B6_1C0_1FA});
	k(3,  192'h269_283_2A3_2C9_2F4_326_35E_39A_3D9_019_059_095_0CE_101_12E_155);
	k(4,  192'h2DE_304_32F_35D_38E_3C2_3F7_02C_061_093_0C2_0EE_116_139_158_173);
	k(5,  192'h2C2_2E5_30B_336_364_395_3C8_3FD_031_065_096_0C4_0EF_116_139_158);
	k(6,  192'h33F_368_393_3BF_3EC_01A_047_073_09E_0C6_0EB_10E_12D_14A_163_179);
	k(7,  192'h302_326_34C_374_39F_3CB_3F8_024_051_07C_0A5_0CC_0F0_112_130_14C);
	k(8,   96'h333_390_3F6_05C_0BB_10D_150_183);
	k(9,   96'h307_349_392_3ED_030_07E_0C6_105);
	k(10,  96'h342_37B_3B7_3F6_035_073_0AD_0E3);

	// GB 2,076,205, Tables VI and VIII. US 4,331,836 Table VI supplies
	// K2 code 15 and the pitch entries at codes 17 and 1A (all hex).
	chip = TMC0281;
	parameters(128'h00_00_01_01_02_03_05_07_0A_0F_15_1E_2B_3D_56_00, {
		128'h00_2A_D4_32_B2_12_25_14_02_E1_C5_02_5F_5A_05_0F,
		128'h26_FC_A5_A5_D6_DD_DC_FC_25_2B_22_21_0F_FF_F8_EE,
		 72'hED_EF_F7_F6_FA_00_03_02_01});
	k(1, {192'h20B_20F_213_218_220_229_234_242_255_26B_286_2A8_2CF_2FD_332_36C,
	      192'h3AA_3EB_02D_06E_0AB_0E3_115_140_165_184_19D_1B2_1C3_1D0_1DA_1E2});
	k(2, {192'h2A3_2B8_2CF_2E8_304_321_340_362_384_3A8_3CD_3F2_017_03C_061_085,
	      192'h0A7_0C7_0E6_103_11E_136_14D_162_174_185_194_1A1_1AD_1B7_1C1_1FA});
	k(3,  192'h273_293_2B9_2E6_31B_356_398_3DC_023_068_0A9_0E4_119_146_16C_18C);
	k(4,  192'h28F_2B2_2DB_30B_341_37D_3BD_3FF_040_080_0BC_0F3_123_14C_16F_18D);
	k(5,  192'h2C1_2E2_306_32D_358_386_3B6_3E7_018_049_079_0A7_0D2_0F9_11D_13E);
	k(6,  192'h2DE_304_32F_35D_38E_3C2_3F7_02C_061_093_0C2_0EE_116_139_158_173);
	k(7,  192'h2DD_300_328_352_380_3B0_3E1_013_045_075_0A3_0CE_0F6_118_13C_159);
	k(8,   96'h326_37B_3DA_03B_098_0EB_131_169);
	k(9,   96'h31E_363_3AE_3FD_04C_097_0DC_118);
	k(10,  96'h34D_386_3C3_001_03E_07B_0B3_0E7);
	// Check the D revision against both sets of verified tables.
	for (i = 0; i < 16; i = i+1)
		if (energy_tab(TMC0281D, i) !== energy_tab(CD2801, i)) $fatal(1, "TMC0281D energy %d",i);
	for (i = 0; i <= 40; i = i+1)
		if (chirp_tab(TMC0281D, i) !== chirp_tab(TMC0281, i)) $fatal(1, "TMC0281D chirp %d",i);
	$display("PASS TI energy, pitch, K1-K10, chirp and interpolation tables for all three chips");
	$finish;
end
endmodule
