// Load the release panels across the I/O and video clock domains.
module panel_rom_tb;
reg io_clk = 0, clk = 0, download = 0, clear = 0, wr = 0, frame_start = 0;
reg [26:0] addr;
reg [16:0] pixel_addr = 0;
reg [7:0] data;
wire enabled, cap;
wire [23:0] rgb;
always #2 io_clk = ~io_clk;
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
		@(negedge io_clk);
		download = 1;
		for (i = 0; i < length; i = i+1) begin
			if (i % 101 == 0) begin
				wr = 0;
				@(negedge io_clk);
			end
			wr = 1;
			addr = i;
			data = bytes[i] ^ (i == flip);
			@(negedge io_clk);
		end
		download = 0;
		wr = 0;
		repeat (4) @(negedge io_clk);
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
	check_panel("releases/Speak1978.pnl");
	load("releases/Speak1980.pnl", SIZE-1, -1, 0);
	load("releases/Speak1980.pnl", SIZE, 0, 0);
	load("releases/Speak1980.pnl", SIZE, 196, 1);
	load("releases/Speak1980.pnl", SIZE, SIZE-1, 1);
	check_panel("releases/Speak1980.pnl");
	check_panel("releases/SpeakJapan.pnl");
	check_panel("releases/DicteeMagique.pnl");
	check_panel("releases/SpeakNRead.pnl");
	check_panel("releases/SpeakNMath.pnl");
	check_panel("releases/Grillo.pnl");
	clear = 1;
	repeat (4) @(negedge io_clk);
	if (enabled) $fatal(1, "firmware load retained wrong panel");
	$display("PASS panel replacement, edited panels, size, signature, every pixel and key mask");
	$finish;
end
endmodule
