// Author: Andrea Bogazzi

// TI US 4,403,965, Figs. 5 and 10-11. One product enters the pipeline
// every T period. Its result reaches the summer eight periods later.
//
// T       multiplier inputs          summer output
// 1..8    K10*B9 through K3*B2       new B8..B1
// 9..10   K2*B1, K1*Y                U9, U8
// 11      energy * excitation        U7
// 12..18  K9*U8 through K3*U2        U6..U0
// 19      K2*U1                      next U10
// 20      K1*U0                      new B9
module tms51xx_lattice (
	input                clk, reset, tick,
	input          [4:0] t,
	input  signed  [9:0] coefficient,
	input  signed  [7:0] excitation,
	output reg signed [13:0] y
);

reg signed [13:0] stack [0:8];
reg signed [13:0] last, delayed, next_y;
wire signed [13:0] operand = t == 10 ? y :
                              t == 11 ? {excitation, 6'b0} :
                              t >= 12 ? delayed : last;
wire signed [13:0] product;
tms51xx_mult mult(
    .clk         ( clk         ),
    .enable      ( tick        ),
    .coefficient ( coefficient ),
    .value       ( operand     ),
    .product     ( product     )
);

// Ignore the preceding utterance's products until the pipeline refills.
reg [7:0] valid;
wire signed [13:0] term = valid[7] ? product : 14'sd0;
wire signed [13:0] base = t == 8 ? y :
                           t == 9 ? stack[8] :
                           t == 19 ? 14'sd0 :
                           t == 20 || t < 8 ? stack[7] : last;
wire signed [13:0] sum = base + ((t >= 9 && t <= 18) ? -term : term);

integer i;
always @(posedge clk) begin
	if (reset) begin
		valid <= 0;
		last <= 0;
		delayed <= 0;
		next_y <= 0;
		y <= 0;
		for (i = 0; i < 9; i = i+1) stack[i] <= 0;
	end else if (tick) begin
		valid <= {valid[6:0], 1'b1};
		last <= sum;
		delayed <= last;
		// Store U10, then B8..B1. B9 goes straight back through last.
		if (t == 20 || t <= 8) begin
			stack[0] <= t == 20 ? last : sum;
			for (i = 1; i < 9; i = i+1) stack[i] <= stack[i-1];
		end
		if (t == 18) next_y <= sum;
		if (t == 9) y <= next_y;
	end
end

endmodule
