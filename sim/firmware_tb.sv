module firmware_tb;
reg clk = 0, reset = 1, download = 0, wr = 0;
reg [10:0] ps2 = 0;
reg [7:0] pad = 0;
wire [5:0] focus;
reg [26:0] addr = 0;
reg [7:0] data;
wire [143:0] digits;
wire powered, english;
bit us;
integer size;
reg patent_filter = 0, selected = 0;
wire signed [15:0] audio;
always #1 clk = ~clk;
grillo dut (
	.clk(clk), .reset(reset), .pad(pad), .focus(focus), .pressed(), .ps2_key(ps2), .patent_filter(patent_filter), .powered(powered), .english(english),
	.digits(digits), .cart_download(1'b0), .download(download), .wr(wr), .addr(addr), .data(data), .audio(audio)
);
integer fd, pcm, patent_pcm, i;
string path;
reg [7:0] image [0:39295];
integer samples = 0;
integer transfers = 0;
integer voice = 0;
always @(posedge clk) begin
	if (dut.m0) transfers = transfers + 1;
	if (dut.ce_sample) begin
		// Record both histories while checking the actual board output.
		if (audio !== (selected ? dut.patent_pcm : dut.pcm))
			$fatal(1,"filter switch at sample %d",samples);
		selected <= patent_filter;
		if (pcm != 0) $fwrite(pcm,"%c%c",dut.pcm[7:0],dut.pcm[15:8]);
		if (patent_pcm != 0) $fwrite(patent_pcm,"%c%c",dut.patent_pcm[7:0],dut.patent_pcm[15:8]);
		if (audio > 128 || audio < -128) voice = voice + 1;
		if ($test$plusargs("trace") && samples % 800 == 0) begin
			$display("sample %d %h R=%h pc=%h op=%h x=%h y=%h a=%h bits=%d voiced=%d",samples,digits,dut.r,{dut.cpu.pa,dut.cpu.pc},dut.cpu.op,dut.cpu.x,dut.cpu.y,dut.cpu.a,transfers,voice);
			$fflush();
		end
		samples = samples + 1;
	end
end

// R8 is disconnected on the eight-digit US panel.
wire [143:0] visible = {us ? 16'd0 : digits[143:128], digits[127:0]};
wire [143:0] prompt = us ? 144'h0000_00f7_0000_0000_0038_0038_00f9_00f3_00ed :
                           144'h0000_00f7_0000_0309_1430_0309_20f3_0039_00ed;
task load(input bit corrupt);
	begin
		download = 1;
		repeat (3) @(negedge clk);
		for (i = 0; i < size; i = i+1) begin
			wr = 1;
			addr = i[26:0];
			data = image[i] ^ {7'd0,corrupt && i == 16384};
			@(negedge clk);
			wr = 0;
			@(negedge clk);
		end
		download = 0;
		@(negedge clk);
		while (!dut.done) @(negedge clk);
		if (dut.firmware !== !corrupt || english !== (us && !corrupt)) $fatal(1,"Firmware verification");
	end
endtask

task select_key(input [5:0] expected);
	begin
		if (focus !== expected) $fatal(1,"pad focus %d, expected %d",focus,expected);
		pad = 8'h10;
		repeat (2000000) @(negedge clk);
		pad = 0;
		repeat (2000000) @(negedge clk);
	end
endtask

task press(input [8:0] code);
	begin
		ps2 = {~ps2[10],1'b1,code};
		repeat (2000000) @(negedge clk); // 100 ms
		ps2 = {~ps2[10],1'b0,code};
		repeat (2000000) @(negedge clk);
	end
endtask

initial begin
	if (!$value$plusargs("image=%s",path)) $fatal(1,"expected +image=...");
	us = $test$plusargs("english");
	size = us ? 39296 : 22912;
	fd = $fopen(path,"rb");
	if (fd == 0 || $fread(image,fd) != size) $fatal(1,"bad image");
	$fclose(fd);
	if ($value$plusargs("pcm=%s",path)) pcm = $fopen(path,"wb");
	if ($value$plusargs("patent_pcm=%s",path)) patent_pcm = $fopen(path,"wb");
	repeat (8) @(negedge clk);
	reset = 0;
	load(1);
	load(0);
	while (samples < 4000) @(negedge clk);
	patent_filter = 1;
	if (dut.use_patent) $fatal(1,"unexpected initial filter");
	while (samples < 12000) @(negedge clk);
	if (visible !== prompt || voice < 4000) $fatal(1,"boot prompt or startup speech");
	select_key(1); // Via
	while (samples < 16000) @(negedge clk);
	patent_filter = 0;
	if (!dut.use_patent) $fatal(1,"patent filter wasn't selected");
	while (samples < 49000) @(negedge clk);
	if (voice < 10000 || transfers < 1000) $fatal(1,"Via speech");
	if (pcm != 0) $fclose(pcm);
	if (patent_pcm != 0) $fclose(patent_pcm);
	pcm = 0;
	patent_pcm = 0;
	pad = 8'h04; // Down from Via to B
	repeat (4) @(negedge clk);
	pad = 0;
	repeat (4) @(negedge clk);
	select_key(11);
	while (samples < 57000) @(negedge clk);
	if (digits[15:0] !== 16'h038f) $fatal(1,"dictation input %h",digits);
	press(9'h006); // Stop
	if (powered || digits !== 0 || audio !== 0) $fatal(1,"Stop");
	select_key(9); // Scrivi
	if (!powered || visible !== prompt) $fatal(1,"Scrivi %h",digits);
	reset = 1;
	repeat (8) @(negedge clk);
	reset = 0;
	repeat (4000000) @(negedge clk);
	if (visible !== prompt) $fatal(1,"OSD reset");
	$display("PASS image CRC, boot, pad Via, both filters, pad B, PS/2 Stop, pad Scrivi and reset");
	$finish;
end
initial #600000000 $fatal(1,"firmware timeout");
endmodule
