module vsm_tb;
reg clk = 0, reset = 1, download = 0, wr = 0;
reg [26:0] addr;
reg [7:0] data;
reg [2:0] phase = 0;
always #1 clk = ~clk;
always @(posedge clk) phase <= phase + 1'b1;
wire busy, done, valid, serial, firmware;
reg cart = 0, m0 = 0, m1 = 0;
reg [3:0] nibble;

// CRC32 of 00..FF repeated 64 times. Accelerate the command clock while
// leaving enough clocks for the VSM's synchronous RAM prefetch.
grillo_vsm #(.EXPECTED_CRC(32'he81722f0), .IT_IMAGE_CRC(32'h01508a07)) dut (
	.clk(clk), .reset(reset), .ce_160k(phase == 0),
	.cart_download(cart), .download(download), .wr(wr), .addr(addr), .data(data),
	.m0(m0), .m1(m1), .rom_add(nibble), .serial(serial), .firmware(firmware),
	.busy(busy), .done(done), .valid(valid)
);

task load(input integer size, input bit corrupt);
	integer i;
	begin
		@(negedge clk);
		download = 1;
		wr = 1;
		for (i = 0; i < size; i = i + 1) begin
			addr = i;
			data = i[7:0] ^ {corrupt && i == 16383, 7'b0};
			@(negedge clk);
		end
		download = 0;
		wr = 0;
	end
endtask

task check(input bit expected);
	begin
		@(negedge clk);
		while (!done) @(negedge clk);
		if (valid !== expected || busy !== 0)
			$fatal(1, "VSM status mismatch, CRC %h", ~dut.crc);
	end
endtask

task module_load(input integer size);
	integer i;
	begin
		@(negedge clk);
		cart = 1;
		wr = 1;
		for (i = 0; i < size; i = i+1) begin
			addr = i;
			data = i[7:0] ^ 8'ha5;
			@(negedge clk);
		end
		cart = 0;
		wr = 0;
		repeat (3) @(negedge clk);
		if (!firmware) $fatal(1,"module displaced firmware");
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
	load(16383, 0); check(0);
	load(16385, 0); check(0);
	load(16384, 0);
	repeat (24) @(negedge clk); // interrupt the address load
	load(16384, 0); check(1);
	load(16384, 1); check(0);
	$display("PASS VSM size, interrupted load, serial CRC and last-bit corruption");
	load(22912, 0); check(1);
	module_load(16384);
	read_byte('h0012, 'h12);
	read_byte('h4000, 'hff);
	read_byte('h8000, 'ha5);
	read_byte('hbfff, 'h5a);
	read_byte('hc000, 'hff);
	reset = 1;
	repeat (3) @(negedge clk);
	reset = 0;
	read_byte('h8000, 'ha5);
	module_load(16383);
	read_byte('h8000, 'hff);
	module_load(16385);
	read_byte('h8000, 'hff);
	module_load(16384);
	load(22912, 0); check(1);
	read_byte('h8000, 'hff);
	$display("PASS module banking, reset, invalid lengths and eject on firmware change");
	$finish;
end
initial #10000000 $fatal(1, "VSM timeout");
endmodule
