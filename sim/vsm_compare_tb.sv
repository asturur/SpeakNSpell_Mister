// Replay transactions with a full ROM clock between command strobes.
module vsm_compare_tb;
reg clk = 0, reset = 1, rise = 0;
reg [6:0] op;
reg [1:0] mode = 0, previous = 0;
wire serial, read_byte;
wire [17:0] address;
reg [7:0] rom [0:16383];
reg [7:0] q;
always #1 clk = ~clk;
always @(posedge clk) begin
	rise <= !rise;
	if (read_byte) q <= rom[address[13:0]];
end

wire [3:0] data_out, data_oe;
assign serial = data_oe[3] ? data_out[3] : 1'b1;

tms6100 mem (
	.clk(clk), .reset(reset), .rise(rise), .fall(!rise),
	.m0(mode[0]), .m1(mode[1]), .add(op[5:2]), .cs_n(1'b0),
	.data_out(data_out), .data_oe(data_oe),
	.banks(16'h0001), .rom_read(read_byte), .rom_addr(address), .rom_data(q)
);

initial begin
	$readmemh("voice.hex", rom);
	@(negedge clk);
	reset = 0;
	while ($fscanf(32'h80000000,"%h",op) == 1) begin
		mode = op[1:0];
		repeat (2) @(negedge clk);
		mode = 0;
		repeat (2) @(negedge clk);
		if (op[6]) $write("%b",serial);
		if (op[1:0] == 3) repeat (2*62) @(negedge clk);
		if (op[1:0] == 1 && previous == 2) repeat (2*14) @(negedge clk);
		previous = op[1:0];
	end
	$display("");
	$finish;
end
endmodule
