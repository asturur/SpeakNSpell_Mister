// Ten-section lattice, based on TI US 4,403,965, Figs. 10 and 11.
// Run a burst of 20 products and drain the pipeline for 8 clocks.
// This retimes the circulating B stack into addressable registers so
// that every sample is complete before the decoder advances its state.
module cd2801_lattice (
	input                clk,
	input                reset,
	input                start,
	input          [7:0] energy,
	input  signed  [7:0] excitation,
	input         [99:0] coefficients, // K1 in bits 9:0, K10 in 99:90
	output signed [13:0] result
);

localparam [4:0] IDLE = 31;
reg [4:0] slot;
reg signed [13:0] b [0:9];
reg signed [13:0] forward;
assign result = b[0];

// Inputs are stable from start until slot 19. Slot 0 issues the
// excitation product, 1..10 issue K10*B9 through K1*B0. In 11..19
// the previous sum is already available for K9*U8 through K1*U0.
wire [4:0] read_index = slot <= 10 ? 5'd10 - slot :
                        slot <= 19 ? 5'd19 - slot : 5'd0;
wire [3:0] index = read_index[3:0];
wire signed [9:0] k = start ? {2'b0,energy} : coefficients[10*index +: 10];
wire signed [13:0] mr = start ? {excitation,6'b0} :
                        slot <= 10 ? b[index] : forward;
wire signed [13:0] product;
cd2801_multiplier multiplier (
	.clk(clk), .enable(start || slot != IDLE),
	.coefficient(k), .value(mr), .product(product)
);

// One 14-bit two's-complement summer. Wrap at every update. Delay
// clipping until the final Y latch reaches the speaker output.
wire [4:0] write_index = slot >= 19 && slot <= 27 ? 5'd28 - slot : 5'd1;
wire [3:0] dest = write_index[3:0];
wire signed [13:0] addend = slot == 8 ? 14'sd0 :
                            slot <= 18 ? forward : b[dest-1'b1];
wire signed [13:0] sum = addend + ((slot >= 9 && slot <= 18) ? -product : product);

integer j;
always @(posedge clk) begin
	if (reset) begin
		slot <= IDLE;
		for (j = 0; j < 10; j = j+1) b[j] <= 0;
	end else if (start) begin
		slot <= 1;
	end else if (slot != IDLE) begin
		// Slots 1..7 flush stale products, including after an aborted sample.
		if (slot >= 8 && slot <= 18) forward <= sum;
		if (slot >= 19) b[dest] <= sum;
		if (slot == 27) b[0] <= forward;
		slot <= slot == 27 ? IDLE : slot + 1'b1;
	end
end
endmodule
