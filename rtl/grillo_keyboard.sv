// Grillo Parlante keyboard. The five active-high K lines are shared
// between the selected R rows and the permanently connected Vss row.
module grillo_keyboard (
	input         clk,
	input         reset,
	input  [10:0] ps2_key,
	input   [7:0] rows,
	input  [39:0] pad_keys,
	output [39:0] pressed,
	output  [4:0] k,
	output  [4:0] vss
);

reg toggle;
reg [44:0] keys;
reg del, home, f1, kp_enter;

always @(posedge clk) begin
	toggle <= ps2_key[10];
	if (reset) begin
		keys <= 0;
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
			default: ;
		endcase
	end
end

// Screen positions 0..9 correspond to K matrix inputs 35..44.
// OR the sources so a release on one cannot clear the other.
wire [44:0] combined = keys | {pad_keys[9:0],5'b0,pad_keys[39:10]} |
                       {f1,7'b0,home,6'b0,kp_enter,del,28'b0};
assign pressed = {combined[29:0],combined[44:35]};
assign vss = combined[44:40];
wire [39:0] matrix = combined[39:0];
reg [4:0] selected;
integer i;
always @* begin
	selected = 0;
	for (i = 0; i < 8; i = i + 1)
		if (rows[i]) selected = selected | matrix[5*i +: 5];
end
assign k = vss | selected;

endmodule
