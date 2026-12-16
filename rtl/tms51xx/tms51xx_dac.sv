// Author: Andrea Bogazzi

// TI 4,403,965 Fig. 11. The two speaker drivers share seven magnitude
// bits. A negative sample inverts Y10..Y4 before driving the other side.
module tms51xx_dac (
	input                clk, reset, strobe,
	input  signed [13:0] y,
	output reg signed [15:0] sample
);
wire negative = y[13];
wire overload = y[12:11] != {2{negative}};
wire [6:0] magnitude = overload ? 7'd127 : y[10:4] ^ {7{negative}};
wire signed [15:0] level = {1'b0, magnitude, 8'b0};
always @(posedge clk) begin
	if (reset) sample <= 0;
	else if (strobe) sample <= negative ? -level : level;
end
endmodule
