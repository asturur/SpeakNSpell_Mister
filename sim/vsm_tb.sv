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

// Two mask configurations sharing the same control and address pins.
reg cs_n = 0;
wire [3:0] parallel, parallel_oe, xor_oe;
wire [17:0] parallel_addr;
wire parallel_read;
reg [7:0] q;
always @(posedge clk) if (parallel_read) q <= parallel_addr[7:0] ^ {2'b0, parallel_addr[13:8]};

tms6100 #(.FOUR_BIT(1), .EXTERNAL_CS(1)) parallel_rom (
	.clk(clk), .reset(reset || download), .rise(rise), .fall(fall),
	.m0(m0), .m1(m1), .add(nibble), .cs_n(cs_n),
	.data_out(parallel), .data_oe(parallel_oe), .banks(16'h0001),
	.rom_read(parallel_read), .rom_addr(parallel_addr), .rom_data(q)
);

tms6100 #(.XOR_CS(1)) xor_rom (
	.clk(clk), .reset(reset || download), .rise(rise), .fall(fall),
	.m0(m0), .m1(m1), .add(nibble), .cs_n(cs_n),
	.data_out(), .data_oe(xor_oe), .banks(16'h0001),
	.rom_read(), .rom_addr(), .rom_data(8'h55)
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
			if (last_fetch != slots - 15) $fatal(1,"branch first byte timing");
			repeat (32) slot(IDLE);
			if (last_fetch != slots - 31) $fatal(1,"branch second byte timing");
			repeat (15) slot(IDLE);
			if (last_fetch != slots - 14) $fatal(1,"branch target timing");
		end else begin
			slot(TB);
			repeat (15) slot(IDLE);
		end
	end
endtask

task check_nibble(input [3:0] expected);
	begin
		slot(TB);
		repeat (7) slot(IDLE);
		if (parallel_oe !== 15 || parallel !== expected)
			$fatal(1,"nibble read got %h expected %h",parallel,expected);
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

task check_parallel_bank;
	integer i;
	reg [7:0] value;
	begin
		seek(0, 0);
		for (i = 0; i < 16384; i = i+1) begin
			value = i[7:0] ^ {2'b0, i[13:8]};
			check_nibble(value[3:0]);
			check_nibble(value[7:4]);
		end
		slot(TB);
		slot(IDLE);
		if (parallel_oe !== 0) $fatal(1,"parallel output past end of bank");
	end
endtask

initial begin
	#10 reset = 0;
	two_banks = 1;
	load(39296, 0);
	// Power-up dummy address, dummy transfer and 16-clock wait.
	nibble = 0;
	slot(LA);
	slot(IDLE);
	slot(TB);
	repeat (15) slot(IDLE);
	seek('h00af, 0);
	if (parallel_oe !== 0 || xor_oe !== 0) $fatal(1,"driving on dummy");
	check_nibble(4'hf);
	if (xor_oe !== 8) $fatal(1,"XOR bank 0");
	cs_n = 1;
	slot(IDLE);
	if (parallel_oe !== 0 || xor_oe !== 0) $fatal(1,"external deselect");
	cs_n = 0;
	check_nibble(4'ha);
	check_nibble(4'h0);
	check_nibble(4'hb);
	check_parallel_bank();
	seek('h20000, 0);
	slot(TB);
	slot(IDLE);
	if (xor_oe !== 0) $fatal(1,"XOR bank 8 inactive");
	cs_n = 1;
	slot(IDLE);
	if (xor_oe !== 8) $fatal(1,"XOR bank 8 active");
	cs_n = 0;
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
	// Pointer 7f a5 straddles the cartridge boundary. The second
	// read selects bank two and the 14-bit offset is 3fa5.
	seek('h7fff, 1);
	check_byte('h00);
	check_byte('h03);
	read_byte('h10000, 'hff);
	read_byte('h3ffff, 'hff);
	check_byte('h00);
	read_byte('hbfff, 'h5a);
	check_byte('hff);
	reset = 1;
	repeat (3) @(negedge clk);
	reset = 0;
	read_byte('h8000, 'ha5);

	// CD2614 repeats every 4 KiB. Distinguish the old full-size bank.
	load('h6980, 0);
	dut.rom['h4000] = 8'h35;
	read_byte('h5000, 'h35);
	read_byte('h6000, 'h35);
	read_byte('h7000, 'h35);
	load(39296, 0);
	dut.rom['h4000] = 8'h35;
	read_byte('h5000, 'h80);

	two_banks = 0;
	load(22912, 0);
	read_byte('h3fff, 'h7f);
	read_byte('h4000, 'hff);
	read_byte('h8000, 'hff);
	load(1, 1);
	read_byte('h8000, 'ha5);
	$display("PASS TMS6100 strobes, 32768 nibbles, bank carry, branch, cartridge, reset and eject");
	$finish;
end
initial #10000000 $fatal(1, "VSM timeout");
endmodule
