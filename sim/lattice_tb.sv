// ROM-free cross-check. The reference uses an ordinary full-precision
// multiply and a direct, unscheduled ten-section recurrence.
module lattice_tb;
reg clk = 0, reset = 1, tick = 0, enable = 0;
always #1 clk = ~clk;
reg signed [9:0] k;
reg signed [13:0] mr;
wire signed [13:0] p;
tms51xx_mult mul (.clk(clk), .enable(enable), .coefficient(k), .value(mr), .product(p));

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
reg [4:0] t;
reg signed [9:0] coefficient;
tms51xx_lattice filter (.clk(clk), .reset(reset), .tick(tick), .t(t),
	.coefficient(coefficient), .excitation(excitation), .y(result));

task automatic period(input integer slot);
	begin
		t = slot[4:0];
		if (slot == 11) coefficient = {2'b0, energy};
		else coefficient = coeffs[10*((slot <= 10 ? 10 : 20) - slot) +: 10];
		tick = 1;
		@(negedge clk);
		tick = 0;
		repeat (2) @(negedge clk);
	end
endtask

reg signed [13:0] u [0:10], b [0:9], next_b [0:9], seed;
task automatic check_sample;
	integer tap;
	begin
		u[10] = seed;
		seed = multiply({2'b00,energy},{excitation,6'b0});
		for (tap = 9; tap >= 0; tap = tap-1)
			u[tap] = u[tap+1] - multiply(coeffs[10*tap +: 10],b[tap]);
		for (tap = 9; tap > 0; tap = tap-1)
			next_b[tap] = b[tap-1] + multiply(coeffs[10*(tap-1) +: 10],u[tap-1]);
		next_b[0] = u[0];
		// Energy enters at T11 of the preceding cycle. B9 returns first.
		for (tap = 1; tap <= 20; tap = tap+1) begin
			period(tap);
			if (tap <= 8 && filter.last !== b[9-tap]) $fatal(1,"B%0d",9-tap);
			if (tap == 9 && result !== b[0]) $fatal(1,"Y latch");
			if (tap >= 9 && tap <= 18 && filter.last !== u[18-tap])
				$fatal(1,"T%0d expected %d got %d",tap,u[18-tap],filter.last);
			if (tap == 20 && filter.last !== next_b[9]) $fatal(1,"B9");
		end
		for (tap = 0; tap < 10; tap = tap+1) b[tap] = next_b[tap];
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
	reset = 0; excitation = 64; energy = 114; coeffs = '1;
	@(negedge clk);
	for (i = 1; i <= 20; i = i+1) period(i);
	period(1);
	reset = 1;
	@(negedge clk);
	reset = 0;
	seed = 0;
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
