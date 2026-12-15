module pad_tb;
reg clk = 0, reset = 1, powered = 1;
reg [7:0] pad = 0, rows = 0;
reg [10:0] ps2 = 0;
wire [5:0] focus;
wire [39:0] held, pressed;
wire [4:0] k, vss;
always #1 clk = ~clk;
grillo_pad #(.DELAY_MS(4), .REPEAT_MS(2)) navigator (
	.clk(clk), .reset(reset), .ms_tick(1'b1), .powered(powered),
	.pad(pad), .focus(focus), .held(held)
);
grillo_keyboard keyboard (
	.clk(clk), .reset(reset), .ps2_key(ps2), .rows(rows),
	.pad_keys(held), .pressed(pressed), .k(k), .vss(vss)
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

integer i, r, scan_row;
reg [4:0] expected;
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
		// Stop..Aiuto on R7, Indovina..Scrivi on Vss, A..Controllo on R0..R5.
		scan_row = i < 5 ? 7 : i < 10 ? -1 : (i-10)/5;
		expected = 5'b1 << (i%5);
		if (vss !== (scan_row == -1 ? expected : 0)) $fatal(1,"Vss %d",i);
		for (r = 0; r < 8; r = r+1) begin
			rows = 1 << r;
			@(negedge clk);
			if (k !== (scan_row == -1 || scan_row == r ? expected : 0))
				$fatal(1,"matrix key %d, row %d",i,r);
		end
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
	if (vss !== 16) $fatal(1,"Scrivi wake");
	$display("PASS all 40 pad keys, matrix, wrap, repeat, shortcuts, PS/2 overlap and wake");
	$finish;
end
endmodule
