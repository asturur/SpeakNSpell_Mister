// Feed the same command transactions as the MAME probe. Allow the
// synchronous RAM prefetch to finish between commands.
module vsm_compare_tb;
reg clk = 0, enable = 0;
reg [6:0] op;
wire serial;
always #1 clk = ~clk;

tms6100_vsm mem (
	.clk(clk), .reset(1'b0), .banks(4'b0001), .clk_en(enable), .m0(op[0]), .m1(op[1]),
	.add8(op[5]), .add4(op[4]), .add2(op[3]), .add1(op[2]),
	.data_out(serial), .wb_adr_i(18'd0), .wb_dat_i(8'd0),
	.wb_we_i(1'b0), .wb_sel_i(1'b0), .wb_stb_i(1'b0), .wb_cyc_i(1'b0)
);

initial begin
	$readmemh("voice.hex",mem.rom);
	while ($fscanf(32'h80000000,"%h",op) == 1) begin
		@(negedge clk);
		enable = 1;
		@(negedge clk);
		enable = 0;
		repeat (6) @(negedge clk);
		if (op[6]) $write("%b",serial);
	end
	$display("");
	$finish;
end
endmodule
