module pad_tb;
reg math_mode = 0, spanish = 0;
wire wake;
reg clk = 0, reset = 1, powered = 1;
reg [7:0] pad = 0, rows = 0;
reg [10:0] ps2 = 0;
wire [5:0] focus;
wire [39:0] held, pressed;
wire [4:0] k;
always #1 clk = ~clk;
grillo_pad #(.DELAY_MS(4), .REPEAT_MS(2)) navigator (
	.math_mode(math_mode), .spanish(spanish),
	.clk(clk), .reset(reset), .ms_tick(1'b1), .powered(powered),
	.pad(pad), .focus(focus), .held(held)
);
grillo_keyboard keyboard (
	.math_mode(math_mode), .spanish(spanish), .wake(wake),
	.clk(clk), .reset(reset), .ps2_key(ps2), .rows(rows),
	.pad_keys(held), .pressed(pressed), .k(k)
);

task drive(input [7:0] value);
	begin
		pad = value;
		@(negedge clk);
	end
endtask
task tap(input [7:0] value);
	begin
		drive(value);
		drive(0);
	end
endtask

// Math contact numbers are 5*R + bit, in physical row order.
integer i, r, scan_row, pos, contact;
reg [5:0] positions [0:27], contacts [0:27];
reg [8:0] codes [0:27];
task check_math(input bit keyboard_input);
	begin
		rows = 0;
		@(negedge clk);
		if (pressed !== (40'b1 << pos) || k !== 0 || wake !== (pos == 9))
			$fatal(1,"Math key %d, PS/2 %b",pos,keyboard_input);
		for (r = 0; r < 8; r = r+1) begin
			rows = 1 << r;
			@(negedge clk);
			if (k !== (r == contact/5 ? (5'b1 << (contact%5)) : 5'b0))
				$fatal(1,"Math key %d R%d",pos,r);
		end
	end
endtask
// PS/2 scan codes in Spanish panel order, starting at the low end.
localparam [359:0] SPANISH_CODES = {
	9'h05a, 9'h01a, 9'h035, 9'h022, 9'h02a, 9'h03c, 9'h02c, 9'h01b, 9'h04a, 9'h02d,
	9'h015, 9'h04d, 9'h044, 9'h04c, 9'h031, 9'h03a, 9'h049, 9'h04b, 9'h042, 9'h03b,
	9'h043, 9'h033, 9'h034, 9'h02b, 9'h024, 9'h023, 9'h041, 9'h021, 9'h032, 9'h01c,
	9'h005, 9'h006, 9'h03d, 9'h036, 9'h02e, 9'h025, 9'h066, 9'h01e, 9'h016, 9'h052
};
task check_spelling(input integer index);
	reg [4:0] expected;
	begin
		// First five keys on R7, next five on Vss, other three rows on R0..R5.
		scan_row = index < 5 ? 7 : index < 10 ? -1 : (index-10)/5;
		expected = 5'b1 << (index%5);
		rows = 0;
		@(negedge clk);
		if (k !== (scan_row == -1 ? expected : 0)) $fatal(1,"Vss %d",index);
		for (r = 0; r < 8; r = r+1) begin
			rows = 1 << r;
			@(negedge clk);
			if (k !== (scan_row == -1 || scan_row == r ? expected : 0))
				$fatal(1,"matrix key %d, row %d",index,r);
		end
	end
endtask

initial begin
	drive(0);
	reset = 0;
	drive(0);
	if (focus !== 1) $fatal(1,"initial focus");
	tap(2);
	for (i = 0; i < 40; i = i+1) begin
		if (focus !== i[5:0]) $fatal(1,"cursor %d instead of %d",focus,i);
		drive(16);
		if (held !== (40'b1 << i) || pressed !== held) $fatal(1,"key %d",i);
		check_spelling(i);
		drive(0);
		if (pressed !== 0 || k !== 0) $fatal(1,"release");
		tap(1);
		if (i%10 == 9) tap(4);
	end
	if (focus !== 0) $fatal(1,"wrap right/down");
	tap(10);
	if (focus !== 39) $fatal(1,"wrap left/up");
	tap(15);
	if (focus !== 39) $fatal(1,"opposite directions");
	drive(1);
	repeat (3) drive(1);
	if (focus !== 30) $fatal(1,"initial delay");
	drive(1);
	if (focus !== 31) $fatal(1,"first repeat");
	repeat (2) drive(1);
	if (focus !== 32) $fatal(1,"second repeat");
	repeat (8) drive(17);
	if (pressed !== (40'b1 << 32)) $fatal(1,"moving while held");
	drive(32);
	if (pressed !== (40'b1 << 38)) $fatal(1,"Cancella");
	drive(64);
	if (pressed !== (40'b1 << 39)) $fatal(1,"Controllo");
	drive(128);
	if (pressed !== 2) $fatal(1,"Via");
	ps2 = {1'b1,1'b1,9'h016};
	drive(128);
	drive(0);
	if (pressed !== 2) $fatal(1,"pad release cleared PS/2");
	ps2 = {1'b0,1'b0,9'h016};
	drive(128);
	if (pressed !== 2) $fatal(1,"PS/2 release cleared pad");
	drive(0);
	tap(4);
	tap(2);
	tap(2);
	drive(16);
	if (pressed !== 1) $fatal(1,"Stop");
	powered = 0;
	repeat (4) drive(16);
	if (pressed !== 0 || focus !== 9) $fatal(1,"held Stop powered on");
	drive(0);
	drive(16);
	if (!wake || k !== 16) $fatal(1,"Scrivi wake");
	$display("PASS all 40 pad keys, matrix, wrap, repeat, shortcuts, PS/2 overlap and wake");
	spanish = 1;
	reset = 1;
	powered = 1;
	drive(0);
	reset = 0;
	drive(0);
	if (focus != 1) $fatal(1,"Spanish initial Listo");
	drive(32);
	if (pressed != 40'b1 << 3) $fatal(1,"Borra");
	drive(64);
	if (pressed != 40'b1 << 39) $fatal(1,"Entra");
	drive(128);
	if (pressed != 2) $fatal(1,"Listo");
	drive(0);
	tap(2);
	for (i = 0; i < 40; i = i+1) begin
		drive(16);
		if (pressed !== (40'b1 << i) || wake !== (i == 9)) $fatal(1,"Spanish pad %d",i);
		ps2 = {~ps2[10], 1'b1, SPANISH_CODES[9*i +: 9]};
		drive(0);
		if (pressed !== (40'b1 << i) || wake !== (i == 9)) $fatal(1,"Spanish PS/2 %d",i);
		check_spelling(i);
		ps2 = {~ps2[10], 1'b0, SPANISH_CODES[9*i +: 9]};
		drive(0);
		if (pressed !== 0 || k !== 0) $fatal(1,"Spanish release");
		tap(1);
		if (i%10 == 9) tap(4);
	end
	$display("PASS all 40 Spanish keys via pad and PS/2, R0..R7, Vss, wake and shortcuts");
	spanish = 0;
	math_mode = 1;
	reset = 1;
	powered = 1;
	drive(0);
	reset = 0;
	drive(0);
	if (focus != 29) $fatal(1,"Math initial Go");
	drive(32);
	if (pressed != 40'b1 << 30) $fatal(1,"Math Clear");
	drive(64);
	if (pressed != 40'b1 << 39) $fatal(1,"Math Enter");
	drive(128);
	if (pressed != 40'b1 << 29) $fatal(1,"Math Go");
	drive(0);
	tap(8);
	tap(8);
	tap(1);
	tap(2);
	if (focus != 9) $fatal(1,"Math wrap");
	tap(1);
	positions[0] = 0; contacts[0] = 23; codes[0] = 9'h01d;
	positions[1] = 2; contacts[1] = 7; codes[1] = 9'h03d;
	positions[2] = 3; contacts[2] = 12; codes[2] = 9'h03e;
	positions[3] = 4; contacts[3] = 3; codes[3] = 9'h046;
	positions[4] = 5; contacts[4] = 28; codes[4] = 9'h14a;
	positions[5] = 8; contacts[5] = 33; codes[5] = 9'h02c;
	positions[6] = 9; contacts[6] = 34; codes[6] = 9'h005;
	positions[7] = 10; contacts[7] = 22; codes[7] = 9'h049;
	positions[8] = 12; contacts[8] = 6; codes[8] = 9'h025;
	positions[9] = 13; contacts[9] = 11; codes[9] = 9'h02e;
	positions[10] = 14; contacts[10] = 2; codes[10] = 9'h036;
	positions[11] = 15; contacts[11] = 27; codes[11] = 9'h07c;
	positions[12] = 18; contacts[12] = 32; codes[12] = 9'h035;
	positions[13] = 19; contacts[13] = 18; codes[13] = 9'h006;
	positions[14] = 20; contacts[14] = 21; codes[14] = 9'h041;
	positions[15] = 22; contacts[15] = 5; codes[15] = 9'h016;
	positions[16] = 23; contacts[16] = 10; codes[16] = 9'h01e;
	positions[17] = 24; contacts[17] = 1; codes[17] = 9'h026;
	positions[18] = 25; contacts[18] = 26; codes[18] = 9'h07b;
	positions[19] = 28; contacts[19] = 31; codes[19] = 9'h03c;
	positions[20] = 29; contacts[20] = 17; codes[20] = 9'h015;
	positions[21] = 30; contacts[21] = 20; codes[21] = 9'h066;
	positions[22] = 32; contacts[22] = 0; codes[22] = 9'h045;
	positions[23] = 33; contacts[23] = 4; codes[23] = 9'h071;
	positions[24] = 34; contacts[24] = 29; codes[24] = 9'h024;
	positions[25] = 35; contacts[25] = 25; codes[25] = 9'h079;
	positions[26] = 38; contacts[26] = 30; codes[26] = 9'h043;
	positions[27] = 39; contacts[27] = 16; codes[27] = 9'h05a;
	for (i = 0; i < 28; i = i+1) begin
		pos = positions[i];
		contact = contacts[i];
		if (focus !== pos[5:0]) $fatal(1,"Math cursor %d",i);
		drive(16);
		check_math(0);
		drive(0);
		ps2 = {~ps2[10],1'b1,codes[i]};
		drive(0);
		check_math(1);
		ps2 = {~ps2[10],1'b0,codes[i]};
		drive(0);
		if (pressed !== 0) $fatal(1,"Math release");
		tap(1);
		if (i%7 == 6) tap(4);
	end
	tap(2);
	tap(2);
	tap(2);
	if (focus != 5) $fatal(1,"Math reverse skip");
	$display("PASS all 28 Math keys via pad and PS/2, R0..R7, gaps, wake and shortcuts");
	$finish;
end
endmodule
