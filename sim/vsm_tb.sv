module vsm_tb;
reg clk = 0, reset = 1, download = 0, wr = 0;
reg [26:0] addr;
reg [7:0] data;
reg two_banks = 0;
always #1 clk = ~clk;
wire serial;
reg cart = 0, m0 = 0, m1 = 0;
reg [3:0] nibble;

grillo_vsm dut (
	.clk(clk), .reset(reset), .two_banks(two_banks),
	.cart_download(cart), .download(download), .wr(wr), .addr(addr), .data(data),
	.m0(m0), .m1(m1), .rom_add(nibble), .serial(serial)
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

task transfer(input bit load_addr);
	begin
		m1 = load_addr;
		m0 = !load_addr;
		@(negedge clk);
		m1 = 0;
		m0 = 0;
		repeat (6) @(negedge clk);
	end
endtask

task read_byte(input [19:0] start, input [7:0] expected);
	integer i;
	reg [7:0] value;
	begin
		for (i = 0; i < 5; i = i+1) begin
			nibble = start[4*i +: 4];
			transfer(1);
		end
		transfer(0);
		for (i = 0; i < 8; i = i+1) begin
			transfer(0);
			value[i] = serial;
		end
		if (value !== expected) $fatal(1,"serial read %h got %h expected %h",start,value,expected);
	end
endtask

initial begin
	#10 reset = 0;
	two_banks = 1;
	load(39296, 0);
	read_byte('h0012, 'h12);
	read_byte('h3fff, 'h7f);
	read_byte('h4000, 'h80);
	read_byte('h7fff, 'h7f);
	read_byte('h8000, 'hff);

	load(16384, 1);
	read_byte('h4000, 'h80);
	read_byte('h8000, 'ha5);
	read_byte('hbfff, 'h5a);
	read_byte('hc000, 'hff);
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
	$display("PASS speech banks, modified bytes, module load, reset and eject");
	$finish;
end
initial #10000000 $fatal(1, "VSM timeout");
endmodule
