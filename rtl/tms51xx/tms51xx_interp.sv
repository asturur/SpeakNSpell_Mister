// Author: Andrea Bogazzi

// K10..K1 circulate twice per sample. Energy replaces K10 at T11.
// A single signed interpolator serves energy, pitch and all ten taps.
module tms51xx_interp (
	input              clk, reset, tick,
	input tms51xx_pkg::chip_t chip,
	input        [4:0] t,
	input        [2:0] ip,
	input        [3:0] pc,
	input        [4:0] code,
	input              write_cycle, clear_params, zero_high, inhibit,
	output signed [9:0] coefficient,
	output reg   [7:0] pitch
);

reg [7:0] energy;
reg signed [9:0] stack [0:9];
reg signed [9:0] target, pending;
wire is_k = pc >= 2 && pc <= 11;
wire transfer = is_k ? t + {1'b0, pc} == 5'd12 : t == 1;
wire signed [9:0] current = is_k ? stack[0] : {2'b0, pc == 0 ? energy : pitch};
wire signed [10:0] delta = target - current;
wire signed [10:0] step = inhibit && ip != 0 ? 11'sd0 : delta >>> tms51xx_pkg::interp_shift(ip);
wire signed [10:0] updated = current + step;
wire zero = clear_params || (pc >= 6 && zero_high);
wire signed [9:0] tap = is_k && transfer && write_cycle ? pending : stack[0];

assign coefficient = t == 11 ? {2'b0, energy} : tap;

integer i;
always @(posedge clk) begin
	if (reset) begin
		energy <= 0;
		pitch <= 0;
		target <= 0;
		pending <= 0;
		for (i = 0; i < 10; i = i+1) stack[i] <= 0;
	end else if (tick) begin
		for (i = 0; i < 9; i = i+1) stack[i] <= stack[i+1];
		stack[9] <= tap;
		if (t == 17 && !write_cycle) begin
			case (pc)
				0: target <= {2'b0, tms51xx_pkg::energy_tab(chip, code[3:0])};
				1: target <= {2'b0, tms51xx_pkg::pitch_tab(code)};
				default: target <= tms51xx_pkg::k_tab(chip, pc - 4'd2, code);
			endcase
		end
		if (transfer) begin
			if (!write_cycle) pending <= zero ? 10'sd0 : updated[9:0];
			else if (pc == 0) energy <= pending[7:0];
			else if (pc == 1) pitch <= pending[7:0];
		end
	end
end
endmodule
