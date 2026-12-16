// Author: Andrea Bogazzi

// TI US 4,403,965, Figs. 9d and 10a-c. Five radix-4 Booth rows.
// Each enabled clock accepts one signed Q9 coefficient and a 14-bit
// lattice value. Its product is available to the adder eight ticks later.
module tms51xx_mult (
	input                clk,
	input                enable,
	input  signed  [9:0] coefficient,
	input  signed [13:0] value,
	output signed [13:0] product
);

// Each row keeps columns 14..2. The A cells select true or inverted
// bits directly (no low columns and no carry input in the first row).
reg signed [12:0] partial [0:4];
reg signed [13:0] operand [0:3];
reg [8:0] groups [0:3];
always @(posedge clk) if (enable) begin
	operand[0] <= value;
	groups[0] <= coefficient[9:1];
	case (coefficient[1:0])
		2'b00: partial[0] <= 0;
		2'b01: partial[0] <= {value[13],value[13:2]};
		2'b10: partial[0] <= ~value[13:1];
		2'b11: partial[0] <= ~{value[13],value[13:2]};
	endcase
end

// The top bit of a Booth group overlaps the next group. B rows
// include the carry for a negative digit. Sign-extend the retained
// partial sum before adding the next multiple of the multiplicand.
genvar i;
generate
	for (i = 1; i < 5; i = i+1) begin : booth
		wire signed [14:0] mr = {operand[i-1][13],operand[i-1]};
		wire [2:0] digit = groups[i-1][2:0];
		reg signed [14:0] term;
		always @* begin
			case (digit)
				3'b001, 3'b010: term = mr;
				3'b011:         term = mr <<< 1;
				3'b100:         term = -(mr <<< 1);
				3'b101, 3'b110: term = -mr;
				default:        term = 0;
			endcase
		end
		wire signed [14:0] sum = term + {{2{partial[i-1][12]}},partial[i-1]};
		always @(posedge clk) if (enable) partial[i] <= sum[14:2];
		if (i < 4) begin : pass
			always @(posedge clk) if (enable) begin
				operand[i] <= operand[i-1];
				groups[i] <= groups[i-1] >> 2;
			end
		end
	end
endgenerate

// Delay the result to align the two passes through the filter.
// The patent specifies P0 high to compensate for truncation.
reg [12:0] delay1, delay2, delay3;
always @(posedge clk) if (enable) begin
	delay1 <= partial[4];
	delay2 <= delay1;
	delay3 <= delay2;
end
assign product = {delay3,1'b1};
endmodule
