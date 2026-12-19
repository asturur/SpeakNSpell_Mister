// Load the release panels using the shared board clock.
module panel_rom_tb;
reg clk = 0, download = 0, clear = 0, wr = 0, frame_start = 0;
reg [26:0] addr;
reg [16:0] pixel_addr = 0;
reg [7:0] data;
wire enabled, cap;
wire [23:0] rgb;
always #1 clk = ~clk;
panel_rom dut (.*);

localparam SIZE = 71880;
reg [7:0] bytes [0:SIZE];
task load(input string path, input integer length, input integer flip, input bit expected);
	integer fd, i;
	begin
		fd = $fopen(path, "rb");
		if (!fd || $fread(bytes, fd) != SIZE) $fatal(1, "bad panel file %s", path);
		$fclose(fd);
		@(negedge clk);
		download = 1;
		for (i = 0; i < length; i = i+1) begin
			if (i % 101 == 0) begin
				wr = 0;
				@(negedge clk);
			end
			wr = 1;
			addr = i;
			data = bytes[i] ^ (i == flip);
			@(negedge clk);
		end
		download = 0;
		wr = 0;
		repeat (4) @(negedge clk);
		if (enabled) $fatal(1, "new panel visible before start of frame");
		frame_start = 1;
		@(negedge clk);
		frame_start = 0;
		if (enabled !== expected)
			$fatal(1, "panel length %d, modified byte %d", length, flip);
	end
endtask

task check_panel(input string path);
	integer i, entry;
	begin
		load(path, SIZE, -1, 1);
		for (i = 0; i <= 320*224; i = i+1) begin
			pixel_addr = i % (320*224);
			@(negedge clk);
			if (cap !== bytes[196+pixel_addr][6]) $fatal(1, "key mask %d", i);
			if (i > 0) begin
				entry = 4+3*bytes[196+i-1][5:0];
				if (rgb !== {bytes[entry], bytes[entry+1], bytes[entry+2]})
					$fatal(1, "panel colour %d", i-1);
			end
		end
	end
endtask

initial begin
	check_panel("panels/Speak & Spell (US 1978).p78");
	load("panels/Speak & Spell (US 1980).p80", SIZE-1, -1, 0);
	load("panels/Speak & Spell (US 1980).p80", SIZE, 0, 0);
	load("panels/Speak & Spell (US 1980).p80", SIZE, 196, 1);
	load("panels/Speak & Spell (US 1980).p80", SIZE, SIZE-1, 1);
	check_panel("panels/Speak & Spell (US 1980).p80");
	check_panel("panels/Speak & Spell (Japan 1980).p80");
	check_panel("panels/Speak & Spell (Spanish).pro");
	check_panel("panels/La Dictee Magique (1981).pnl");
	check_panel("panels/Speak & Read (1980).rdr");
	check_panel("panels/Speak & Math (1980).mth");
	check_panel("panels/Il Grillo Parlante (1983).pnl");
	clear = 1;
	repeat (4) @(negedge clk);
	if (enabled) $fatal(1, "firmware load retained wrong panel");
	$display("PASS panel replacement, edited panels, size, signature, every pixel and key mask");
	$finish;
end
endmodule
