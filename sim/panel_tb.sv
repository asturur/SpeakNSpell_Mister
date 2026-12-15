// Take one independent measurement per PS/2 make code, starting from reset.
module panel_tb;
reg clk = 0, reset;
reg [10:0] ps2 = 0;
wire [143:0] digits;
wire powered;
always #1 clk = ~clk;
grillo board (
	.eight_digits(), .read_mode(), .clk(clk), .reset(reset), .pad(8'd0), .focus(), .pressed(), .ps2_key(ps2), .patent_filter(1'b0), .powered(powered),
	.digits(digits), .cart_download(1'b0), .download(1'b0), .wr(1'b0), .addr(27'd0), .data(8'd0)
);

task capture(input [8:0] code);
	integer i;
	begin
		reset = 1;
		repeat (5) @(negedge clk);
		reset = 0;
		ps2 = {~ps2[10],1'b1,code};
		repeat (1200) @(negedge clk);
		$write("VFD ");
		for (i = 0; i < 9; i = i+1) $write("%04h", digits[16*i +: 16]);
		$display("");
	end
endtask

reg [8:0] code;
initial begin
	capture(0);
	while ($fscanf(32'h80000000, "%h", code) == 1) capture(code);
	$finish;
end
endmodule
