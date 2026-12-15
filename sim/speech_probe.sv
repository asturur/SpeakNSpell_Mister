// A constant one on the data pin supplies a stop frame.
module speech_probe;
reg clk = 0, reset = 1, pdc = 0, ce = 0;
reg [3:0] ctl = 0;
wire m0, m1, talk;
wire [3:0] rom_add, ctl_out;
integer loads = 0, branches = 0;
integer transfers = 0;
always #1 clk = ~clk;
always @(posedge clk) begin
	if (m0 && m1) branches = branches + 1;
	else if (m0) transfers = transfers + 1;
	else if (m1) begin
		if (rom_add !== 7) $fatal(1,"address");
		loads = loads + 1;
	end
end

cd2801 dut (
	.tmc0281(1'b0),
	.m1(m1), .rom_add(rom_add), .ctl_out(ctl_out),
	.clk(clk), .reset(reset), .pdc(pdc), .ctl(ctl),
	.ce_sample(ce), .m0(m0), .data_bit(1'b1), .talk_status(talk)
);

task send(input [3:0] cmd);
	begin
		ctl = cmd;
		pdc = 1;
		repeat (3) @(negedge clk);
		pdc = 0;
		repeat (32) @(negedge clk);
	end
endtask

initial begin
	repeat (8) @(negedge clk);
	reset = 0;
	send(4'h2); // Load address
	send(4'h7); // Address nibble
	if (loads != 1 || transfers != 0) $fatal(1,"unexpected transfer");
	send(4'ha); // Speak
	if (talk !== 1 || transfers != 1) $fatal(1,"SPEAK or dummy read");
	send(4'he); // test talk, then toggle bus direction
	send(0);
	if (ctl_out !== 1) $fatal(1,"test talk");
	send(0);
	repeat (650) begin
		ce = 1;
		@(negedge clk);
		ce = 0;
		repeat (500) @(negedge clk);
	end
	if (talk !== 0 || transfers != 5) $fatal(1,"stop frame");
	send(4'hc);
	if (branches != 1) $fatal(1,"read and branch");
	send(4'h8);
	send(4'h4); // output read buffer on next falling edge
	send(0);
	if (ctl_out !== 8) $fatal(1,"read bit");
	$display("PASS CD2801 address, dummy read, SPEAK, status, stop frame, branch and CTL readback");
	$finish;
end
endmodule
