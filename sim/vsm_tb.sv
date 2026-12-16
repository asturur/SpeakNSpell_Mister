module vsm_tb;
reg clk = 0, reset = 1, download = 0, wr = 0;
reg [26:0] addr;
reg [7:0] data;
reg two_banks = 0;
always #1 clk = ~clk;
wire serial;
reg cart = 0, m0 = 0, m1 = 0, rise = 0, fall = 0;
reg [3:0] nibble;

grillo_vsm dut (
	.clk(clk), .reset(reset), .two_banks(two_banks),
	.cart_download(cart), .download(download), .wr(wr), .addr(addr), .data(data),
	.rise(rise), .fall(fall), .m0(m0), .m1(m1), .rom_add(nibble), .serial(serial)
);

task load(input integer size, input bit cartridge);
	integer i;
	begin
		@(negedge clk);
		download = !cartridge;
		cart = cartridge;
		wr = 1;
		for (i = 0; i < size; i = i+1) begin
			addr = i[26:0];
			data = i[7:0] ^ (cartridge ? 8'ha5 : 8'h00);
			if (!cartridge && i == 16383) data = 8'h7f;
			@(negedge clk);
		end
		download = 0;
		cart = 0;
		wr = 0;
	end
endtask

localparam [1:0] IDLE = 0, TB = 1, LA = 2, RB = 3;

integer slots = 0;
integer last_fetch;
always @(posedge clk) begin
	if (rise) slots = slots + 1;
	if (dut.read_byte) last_fetch = slots;
end

task slot(input [1:0] mode);
	begin
		{m1, m0} = mode;
		rise = 1;
		@(negedge clk);
		rise = 0;
		@(negedge clk);
		fall = 1;
		@(negedge clk);
		fall = 0;
	end
endtask

task seek(input [19:0] start, input bit indirect);
	integer i;
	begin
		for (i = 0; i < 5; i = i+1) begin
			nibble = start[4*i +: 4];
			slot(LA);
			slot(IDLE);
		end
		if (indirect) begin
			slot(RB);
			repeat (16) slot(IDLE);
			if (last_fetch != slots - 15) $fatal(1,"branch low byte timing");
			repeat (32) slot(IDLE);
			if (last_fetch != slots - 31) $fatal(1,"branch high byte timing");
			repeat (15) slot(IDLE);
			if (last_fetch != slots - 14) $fatal(1,"branch target timing");
		end else begin
			slot(TB);
			repeat (15) slot(IDLE);
		end
	end
endtask

task check_byte(input [7:0] expected);
	integer i;
	reg [7:0] value;
	begin
		for (i = 0; i < 8; i = i+1) begin
			slot(TB);
			slot(IDLE);
			value[i] = serial;
		end
		if (value !== expected) $fatal(1,"serial read got %h expected %h",value,expected);
	end
endtask

task read_byte(input [19:0] start, input [7:0] expected);
	begin
		seek(start, 0);
		check_byte(expected);
	end
endtask

initial begin
	#10 reset = 0;
	two_banks = 1;
	load(39296, 0);
	read_byte('h0012, 'h12);
	read_byte('h3fff, 'h7f);
	check_byte('h80);
	read_byte('h7fff, 'h7f);
	check_byte('hff);

	// M1 held for several clocks loads just one nibble. A held M0
	// transfers just one bit. System clocks alone cannot shift either.
	seek('h0000, 0);
	nibble = 4'h5;
	repeat (3) slot(LA);
	slot(IDLE);
	slot(TB);
	repeat (15) slot(IDLE);
	repeat (4) slot(TB);
	repeat (100) @(negedge clk);
	slot(IDLE);
	if (serial !== 1) $fatal(1,"held transfer");
	slot(TB);
	if (serial !== 1) $fatal(1,"bit changed before rising edge");
	slot(IDLE);
	if (serial !== 0) $fatal(1,"second bit");
	slot(TB);
	slot(IDLE);
	if (serial !== 1) $fatal(1,"third bit");
	repeat (5) begin
		slot(TB);
		slot(IDLE);
		if (serial !== 0) $fatal(1,"repeated address load");
	end

	load(16384, 1);
	read_byte('h4000, 'h80);
	read_byte('h7fff, 'h7f);
	check_byte('ha5);
	// Pointer 7f a5 straddles the cartridge boundary. The upper
	// pointer byte chooses the bank and contributes six offset bits.
	seek('h7fff, 1);
	check_byte('hda);
	check_byte('h25);
	read_byte('h10000, 'hff);
	read_byte('h3ffff, 'hff);
	check_byte('h00);
	read_byte('hbfff, 'h5a);
	check_byte('hff);
	reset = 1;
	repeat (3) @(negedge clk);
	reset = 0;
	read_byte('h8000, 'ha5);

	two_banks = 0;
	load(22912, 0);
	read_byte('h3fff, 'h7f);
	read_byte('h4000, 'hff);
	read_byte('h8000, 'hff);
	load(1, 1);
	read_byte('h8000, 'ha5);
	$display("PASS TMS6100 strobes, bank carry, branch, cartridge, reset and eject");
	$finish;
end
initial #10000000 $fatal(1, "VSM timeout");
endmodule
