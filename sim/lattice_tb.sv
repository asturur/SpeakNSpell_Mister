// ROM-free cross-check. The reference uses an ordinary full-precision
// multiply and a direct, unscheduled ten-section recurrence.
module lattice_tb;
reg clk = 0, reset = 1, start = 0, enable = 0;
always #1 clk = ~clk;
reg signed [9:0] k;
reg signed [13:0] mr;
wire signed [13:0] p;
cd2801_multiplier mul (.clk(clk), .enable(enable), .coefficient(k), .value(mr), .product(p));

function automatic signed [13:0] multiply(input signed [9:0] a, input signed [13:0] v);
	integer full, lost, prefix, shift;
	begin
		// Inverting the first partial product without a carry subtracts
		// one unit before discarding the ten low bits.
		full = a * v - (a[1] ? 1 : 0);
		// At -8192 only, a negative Booth digit can form +16384,
		// which wraps in a 15-bit row. Compute the lost carry from
		// each signed coefficient prefix, independently of recoding.
		if (v == 14'sh2000) begin
			lost = 0;
			for (shift = 2; shift <= 6; shift = shift+2) begin
				prefix = (integer'(a) <<< (30-shift)) >>> (30-shift);
				if (prefix * (-8192) - lost >= (16384 << shift))
					lost = lost + (32768 << shift);
				else if (prefix * (-8192) - lost < -(16384 << shift))
					lost = lost - (32768 << shift);
			end
			full = full - lost;
		end
		multiply = {full[22:10],1'b1};
	end
endfunction

reg signed [13:0] expect_p [0:7];
integer launched = 0;
task automatic push(input [9:0] coeff, input [13:0] data);
	begin
		k = coeff;
		mr = data;
		if (launched >= 8 && p !== expect_p[launched % 8])
			$fatal(1,"product %d expected %d got %d",launched-8,expect_p[launched % 8],p);
		expect_p[launched % 8] = multiply(k,mr);
		launched = launched + 1;
		@(negedge clk);
	end
endtask

reg [7:0] energy;
reg signed [7:0] excitation;
reg [99:0] coeffs;
wire signed [13:0] result;
cd2801_lattice filter (.clk(clk), .reset(reset), .start(start),
	.energy(energy), .excitation(excitation), .coefficients(coeffs), .result(result));

reg signed [13:0] u [0:10], b [0:9];
task automatic check_sample;
	integer tap;
	begin
		u[10] = multiply({2'b00,energy},{excitation,6'b0});
		for (tap = 9; tap >= 0; tap = tap-1)
			u[tap] = u[tap+1] - multiply(coeffs[10*tap +: 10],b[tap]);
		for (tap = 9; tap > 0; tap = tap-1)
			b[tap] = b[tap-1] + multiply(coeffs[10*(tap-1) +: 10],u[tap-1]);
		b[0] = u[0];
		start = 1;
		@(negedge clk);
		start = 0;
		repeat (27) @(negedge clk);
		if (result !== u[0]) $fatal(1,"Y expected %d got %d",u[0],result);
		for (tap = 0; tap < 10; tap = tap+1)
			if (filter.b[tap] !== b[tap]) $fatal(1,"B[%d] mismatch",tap);
	end
endtask

integer i;
initial begin
	@(negedge clk);
	enable = 1;
	if ($test$plusargs("exhaustive")) begin
		for (i = 0; i < 16777216; i = i+1) push(i[23:14], i[13:0]);
	end else begin
		for (i = 0; i < 1024; i = i+1) begin
			push(i[9:0],14'h2000);
			push(i[9:0],14'h1fff);
			push(i[9:0],14'h3fff);
			push(i[9:0],0);
			push(i[9:0],1);
			push(i[9:0],14'h1000);
			push(i[9:0],14'h3000);
			enable = 0;
			@(negedge clk);
			enable = 1;
		end
	end
	repeat (8) push(0,0);
	enable = 0;
	$display("PASS %d multiplier inputs",launched-8);

	// Abort during the return pass. Check that no history survives.
	reset = 0; start = 1; excitation = 64; energy = 114; coeffs = '1;
	@(negedge clk);
	start = 0;
	repeat (22) @(negedge clk);
	reset = 1;
	@(negedge clk);
	reset = 0;
	for (i = 0; i < 10; i = i+1) b[i] = 0;
	for (i = 0; i < 1024; i = i+1) begin
		coeffs = {4'b0,$urandom,$urandom,$urandom};
		excitation = i[7:0];
		energy = i[9:2];
		check_sample();
	end
	$display("PASS 1024 lattice samples and delay histories after reset");
	$finish;
end
endmodule
