// The five K inputs combine selected R rows with the hardwired Vss row.
module grillo_keyboard (
	input         clk,
	input         reset, math_mode,
	output        wake,
	input  [10:0] ps2_key,
	input   [7:0] rows,
	input  [39:0] pad_keys,
	output [39:0] pressed,
	output  [4:0] k,
	output  [4:0] vss
);

reg toggle;
reg [9:0] numpad;
reg plus, minus, times, divide, point, less, greater;
reg [44:0] keys;
reg del, home, f1, kp_enter;

always @(posedge clk) begin
	toggle <= ps2_key[10];
	if (reset) begin
		keys <= 0;
		numpad <= 0;
		{plus, minus, times, divide, point, less, greater} <= 0;
		{del, home, f1, kp_enter} <= 0;
	end else if (toggle != ps2_key[10]) begin
		// PS/2 set 2, bit 8 is the E0 prefix, bit 9 is make/break.
		case (ps2_key[8:0])
			9'h01c: keys[0]  <= ps2_key[9]; // A
			9'h032: keys[1]  <= ps2_key[9];
			9'h021: keys[2]  <= ps2_key[9];
			9'h023: keys[3]  <= ps2_key[9];
			9'h024: keys[4]  <= ps2_key[9];
			9'h02b: keys[5]  <= ps2_key[9]; // F
			9'h034: keys[6]  <= ps2_key[9];
			9'h033: keys[7]  <= ps2_key[9];
			9'h043: keys[8]  <= ps2_key[9];
			9'h03b: keys[9]  <= ps2_key[9];
			9'h042: keys[10] <= ps2_key[9]; // K
			9'h04b: keys[11] <= ps2_key[9];
			9'h03a: keys[12] <= ps2_key[9];
			9'h031: keys[13] <= ps2_key[9];
			9'h044: keys[14] <= ps2_key[9];
			9'h04d: keys[15] <= ps2_key[9]; // P
			9'h015: keys[16] <= ps2_key[9];
			9'h02d: keys[17] <= ps2_key[9];
			9'h01b: keys[18] <= ps2_key[9];
			9'h02c: keys[19] <= ps2_key[9];
			9'h03c: keys[20] <= ps2_key[9]; // U
			9'h02a: keys[21] <= ps2_key[9];
			9'h01d: keys[22] <= ps2_key[9];
			9'h022: keys[23] <= ps2_key[9];
			9'h035: keys[24] <= ps2_key[9];
			9'h01a: keys[25] <= ps2_key[9]; // Z
			9'h052: keys[26] <= ps2_key[9]; // Apostrophe
			9'h045: keys[27] <= ps2_key[9]; // Moduli
			9'h066: keys[28] <= ps2_key[9]; // Cancella
			9'h05a: keys[29] <= ps2_key[9]; // Controllo
			// R6 has no keys.
			9'h006: keys[35] <= ps2_key[9]; // Stop
			9'h016: keys[36] <= ps2_key[9]; // Via
			9'h01e: keys[37] <= ps2_key[9]; // Ritorno
			9'h026: keys[38] <= ps2_key[9]; // Replica
			9'h025: keys[39] <= ps2_key[9]; // Aiuto
			9'h02e: keys[40] <= ps2_key[9]; // Indovina
			9'h036: keys[41] <= ps2_key[9]; // Codice
			9'h03d: keys[42] <= ps2_key[9]; // Alfabeto
			9'h03e: keys[43] <= ps2_key[9]; // Ripeti
			9'h046: keys[44] <= ps2_key[9]; // Scrivi
			// Track aliases independently so releasing one leaves the other held.
			9'h171: del      <= ps2_key[9];
			9'h16c: home     <= ps2_key[9];
			9'h005: f1       <= ps2_key[9];
			9'h15a: kp_enter <= ps2_key[9];
			9'h070: numpad[0] <= ps2_key[9];
			9'h069: numpad[1] <= ps2_key[9];
			9'h072: numpad[2] <= ps2_key[9];
			9'h07a: numpad[3] <= ps2_key[9];
			9'h06b: numpad[4] <= ps2_key[9];
			9'h073: numpad[5] <= ps2_key[9];
			9'h074: numpad[6] <= ps2_key[9];
			9'h06c: numpad[7] <= ps2_key[9];
			9'h075: numpad[8] <= ps2_key[9];
			9'h07d: numpad[9] <= ps2_key[9];
			9'h079: plus <= ps2_key[9];
			9'h07b: minus <= ps2_key[9];
			9'h07c: times <= ps2_key[9];
			9'h14a: divide <= ps2_key[9];
			9'h071: point <= ps2_key[9];
			9'h041: less <= ps2_key[9];
			9'h049: greater <= ps2_key[9];
			default: ;
		endcase
	end
end

// Screen positions 0..9 correspond to K matrix inputs 35..44.
// OR the sources so a release on one cannot clear the other.
wire [44:0] combined = keys | {pad_keys[9:0], 5'b0, pad_keys[39:10]} |
                       {f1, 7'b0, home, 6'b0, kp_enter, del, 28'b0};
// Math has no Vss contacts. Its On key wakes the board independently of R6.
wire [9:0] numbers = numpad | {keys[44:36], keys[27]};
wire [39:0] math_keys = pad_keys | {
	keys[29] | kp_enter, keys[8], 2'b0, plus, keys[4], point, numbers[0], 1'b0, keys[28] | del,
	keys[16] | home, keys[20], 2'b0, minus, numbers[3:1], 1'b0, less,
	keys[35], keys[24], 2'b0, times, numbers[6:4], 1'b0, greater,
	keys[17] | f1, keys[19], 2'b0, divide, numbers[9:7], 1'b0, keys[22]
};
wire [39:0] math_matrix = {
	5'b0,
	math_keys[9], math_keys[8], math_keys[18], math_keys[28], math_keys[38],    // R6: activities and power
	math_keys[34], math_keys[5], math_keys[15], math_keys[25], math_keys[35],   // R5: operators
	1'b0, math_keys[0], math_keys[10], math_keys[20], math_keys[30],
	1'b0, math_keys[19], math_keys[29], math_keys[39], 1'b0,
	2'b0, math_keys[3], math_keys[13], math_keys[23],
	2'b0, math_keys[2], math_keys[12], math_keys[22],
	math_keys[33], math_keys[4], math_keys[14], math_keys[24], math_keys[32]
};
assign pressed = math_mode ? math_keys : {combined[29:0], combined[44:35]};
assign wake = pressed[9];
assign vss = math_mode ? 5'd0 : combined[44:40];
wire [39:0] matrix = math_mode ? math_matrix : combined[39:0];
reg [4:0] selected;
integer i;
always @* begin
	selected = 0;
	for (i = 0; i < 8; i = i + 1)
		if (rows[i]) selected = selected | matrix[5*i +: 5];
end
assign k = vss | selected;

endmodule
