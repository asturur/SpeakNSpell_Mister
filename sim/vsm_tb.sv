module vsm_tb;
reg clk = 0, reset = 1, download = 0, wr = 0;
reg [26:0] addr;
reg [7:0] data;
reg [2:0] phase = 0;
always #1 clk = ~clk;
always @(posedge clk) phase <= phase + 1'b1;
wire busy, done, valid;

// CRC32 of 00..FF repeated 64 times. Accelerate the command clock while
// leaving enough clocks for the VSM's synchronous RAM prefetch.
grillo_vsm #(.EXPECTED_CRC(32'he81722f0)) dut (
	.clk(clk), .reset(reset), .ce_160k(phase == 0),
	.download(download), .wr(wr), .addr(addr), .data(data),
	.m0(1'b0), .m1(1'b0), .rom_add(4'b0),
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

initial begin
	#10 reset = 0;
	load(16383, 0); check(0);
	load(16385, 0); check(0);
	load(16384, 0);
	repeat (24) @(negedge clk); // interrupt the address load
	load(16384, 0); check(1);
	load(16384, 1); check(0);
	$display("PASS VSM size, interrupted load, serial CRC and last-bit corruption");
	$finish;
end
initial #5000000 $fatal(1, "VSM timeout");
endmodule
