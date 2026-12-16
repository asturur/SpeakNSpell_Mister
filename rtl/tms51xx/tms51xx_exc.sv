// Author: Andrea Bogazzi

module tms51xx_exc (
	input              clk, reset, tick,
	input        [4:0] t,
	input tms51xx_pkg::chip_t chip,
	input              unvoiced, pitch_zero,
	input        [7:0] pitch,
	output signed [7:0] excitation
);

reg [12:0] noise;
reg [7:0] address;
reg signed [7:0] chirp;
wire feedback = noise[12] ^ noise[3] ^ noise[2] ^ noise[0];
always @(posedge clk) begin
	if (reset) begin
		noise <= 13'h1fff;
		address <= 0;
		chirp <= 0;
	end else if (tick) begin
		noise <= {noise[11:0], feedback};
		// T12 reads the chirp for the next T11. No address wrap at 64.
		if (t == 12) begin
			chirp <= address < 51 ? tms51xx_pkg::chirp_tab(chip, address[5:0]) : 8'sd0;
			if (pitch_zero || address + 8'd1 >= pitch) address <= 0;
			else address <= address + 8'd1;
		end
	end
end
assign excitation = unvoiced ? (noise[0] ? -8'sd64 : 8'sd64) : chirp;
endmodule
