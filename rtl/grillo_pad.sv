// The focus index is row * 10 + column on every panel.
// MiSTer sends Right, Left, Down, Up, then the four mapped actions.
module grillo_pad #(
	parameter integer DELAY_MS = 350,
	parameter integer REPEAT_MS = 105
) (
	input         clk,
	input         reset,
	input         ms_tick,
	input         powered, math_mode, spanish,
	input   [7:0] pad,
	output  [5:0] focus,
	output [39:0] held
);
reg [1:0] row;
reg [3:0] col;
assign focus = row * 6'd10 + {2'd0, col};

reg [8:0] timer;
reg [3:0] last_dir;
reg armed;
wire [3:0] dir = pad[3:0];
wire action = |pad[7:4];
wire moved = dir != last_dir;
wire step = moved || (ms_tick && timer == 1);

// Disarm across power-off so holding Off cannot trigger On when focus moves.
always @(posedge clk) begin
	last_dir <= dir;
	if (reset || !powered) begin
		row <= reset && math_mode ? 2 : 0;
		col <= reset && !math_mode ? 1 : 9;
		timer <= 0;
	end else if (!action) begin
		if (dir == 0) timer <= 0;
		else if (step) begin
			timer <= moved ? DELAY_MS[8:0] : REPEAT_MS[8:0];
			case (dir[1:0])
				// Math uses columns 0, 2..5 and 8..9 of the shared grid.
				1: col <= col == 9 ? 0 : math_mode && col == 0 ? 2 :
				          math_mode && col == 5 ? 8 : col + 1'b1;
				2: col <= col == 0 ? 9 : math_mode && col == 2 ? 0 :
				          math_mode && col == 8 ? 5 : col - 1'b1;
				default: ;
			endcase
			case (dir[3:2])
				1: row <= row + 1'b1;
				2: row <= row - 1'b1;
				default: ;
			endcase
		end else if (ms_tick && timer != 0) timer <= timer - 1'b1;
	end else begin
		timer <= DELAY_MS[8:0];
	end
	if (reset || (!powered && focus != 9)) armed <= 0;
	else if (!action) armed <= 1;
end

wire [5:0] erase_key = math_mode ? 6'd30 : spanish ? 6'd3 : 6'd38;
wire [5:0] go_key = math_mode ? 6'd29 : 6'd1;
wire [5:0] key = pad[4] ? focus : pad[5] ? erase_key : pad[6] ? 6'd39 : go_key;
assign held = armed && action && (powered || key == 9) ? (40'b1 << key) : 40'b0;
endmodule
