module grillo_tb;
reg clk = 0, reset = 1, download = 0;
reg cart_download = 0;
reg [10:0] ps2 = 0;
wire [143:0] digits;
wire powered;
always #1 clk = ~clk;
grillo dut (
	.clk(clk), .reset(reset), .pad(8'd0), .ps2_key(ps2),
	.focus(), .pressed(), .powered(powered),
	.eight_digits(), .read_mode(), .digits(digits),
	.patent_filter(1'b0), .audio(),
	.cart_download(cart_download), .download(download),
	.wr(1'b0), .addr(27'd0), .data(8'd0)
);

task send_key(input [8:0] code, input bit down);
	begin
		ps2 = {~ps2[10], down, code};
		repeat (1200) @(negedge clk);
	end
endtask
task tap(input [8:0] code);
	begin
		send_key(code, 1);
		send_key(code, 0);
	end
endtask

integer speech = 0, cpu = 0, rom = 0;
initial begin
	repeat (5) @(negedge clk);
	reset = 0;
	repeat (1250) begin
		@(negedge clk);
		speech = speech + dut.ce_640k;
		cpu = cpu + dut.ce_320k;
		rom = rom + dut.ce_160k;
	end
	if (speech !== 40 || cpu !== 20 || rom !== 10) $fatal(1, "clock enables");
	if (digits[31:16] !== 16'h00bd || digits[111:96] !== 16'h003f) $fatal(1, "GRILLO");
	send_key('h1c, 1);
	send_key('h1c, 1);
	if (digits !== {16'h00f7, 128'd0}) $fatal(1, "A or typematic");
	send_key('h1c, 0);
	tap('h1a);
	if (digits !== {16'h1409, 16'h00f7, 112'd0}) $fatal(1, "AZ");
	tap('h171);
	if (digits !== {16'h00f7, 128'd0}) $fatal(1, "Cancella");
	tap('h15a);
	if (dut.diagnostic.message !== "CONTROLLO") $fatal(1, "Controllo");
	tap('h16c);
	if (dut.diagnostic.message !== "   VIA   ") $fatal(1, "Via");
	send_key('h03d, 1);
	if (dut.vss !== 5'b00100 || dut.diagnostic.message !== " ALFABETO") $fatal(1, "Vss");
	send_key('h03d, 0);
	tap('h006);
	if (powered !== 0 || digits !== 0) $fatal(1, "Stop");
	cart_download = 1;
	repeat (4) @(negedge clk);
	cart_download = 0;
	if (powered || dut.voice_memory.cart_loading)
		$fatal(1, "Module transfer woke the diagnostic");
	tap('h005);
	if (powered !== 1 || dut.diagnostic.message !== " SCRIVI  ") $fatal(1, "Scrivi");
	download = 1;
	repeat (700) @(negedge clk);
	if (dut.diagnostic.message !== "  CHECK  ") $fatal(1, "check");
	download = 0;
	repeat (700) @(negedge clk);
	if (dut.diagnostic.message !== "ROM ERROR") $fatal(1, "empty file");
	$display("PASS clocks, keyboard, grid scan, power and ROM status");
	$finish;
end
endmodule
