// ROM-free diagnostic. Scan R0..R8, show the selected Italian key name
// or echo the last nine letters. This is separate from the machine wiring.
module grillo_test (
	input         clk,
	input         reset,
	input         ce,
	input   [4:0] k,
	input   [4:0] vss,
	input         busy,
	input         done,
	input         valid,
	output [15:0] r,
	output [15:0] o
);

reg [3:0] row;
reg [44:0] previous;
reg [71:0] message;
reg typing, stop;
wire [8:0] grid = 9'b1 << row;
assign r = {1'b1, 1'b0, !stop, 4'b0, grid};

// Vss is visible on every scan. Sample it only on R8 and skip the other
// rows while a Vss key is down. Ignore typematic make events.
wire [5:0] base = row * 5;
wire [4:0] pressed = k & ~previous[base +: 5];
wire [2:0] column = pressed[0] ? 0 : pressed[1] ? 1 :
                    pressed[2] ? 2 : pressed[3] ? 3 : 4;
wire [5:0] key = base + {3'b0,column};
wire [7:0] letter = key == 26 ? "'" : ("A" + {2'b0,key});

always @(posedge clk) begin
	if (reset) begin
		row <= 0;
		stop <= 0;
		previous <= 0;
		message <= " GRILLO  ";
		typing <= 0;
	end else if (done) begin
		message <= valid ? "  ROM OK " : "ROM ERROR";
		typing <= 0;
	end else if (ce) begin
		row <= row == 8 ? 0 : row + 1'b1;
		if (busy) begin
			message <= "  CHECK  ";
			typing <= 0;
		end else if (row == 8 || vss == 0) begin
			previous[base +: 5] <= k;
			if (|pressed) begin
				typing <= (key <= 26) || (key == 28);
				case (key)
					27: message <= " MODULI  ";
					28: message <= typing ? {" ",message[71:8]} : "         ";
					29: message <= "CONTROLLO";
					35: stop <= 1;
					36: message <= "   VIA   ";
					37: message <= " RITORNO ";
					38: message <= " REPLICA ";
					39: message <= "  AIUTO  ";
					40: message <= " INDOVINA";
					41: message <= " CODICE  ";
					42: message <= " ALFABETO";
					43: message <= " RIPETI  ";
					44: message <= " SCRIVI  ";
					default: message <= typing ? {message[63:0],letter} : {"        ",letter};
				endcase
			end
		end
	end
end

// Diagnostic font only. The real machine uses the CD2702 output PLA.
function automatic [15:0] glyph(input [7:0] c);
	case (c)
		"A": glyph = 16'h00f7;
		"B": glyph = 16'h038f;
		"C": glyph = 16'h0039;
		"D": glyph = 16'h030f;
		"E": glyph = 16'h00f9;
		"F": glyph = 16'h00f1;
		"G": glyph = 16'h00bd;
		"H": glyph = 16'h00f6;
		"I": glyph = 16'h0309;
		"J": glyph = 16'h001e;
		"K": glyph = 16'h3070;
		"L": glyph = 16'h0038;
		"M": glyph = 16'h1836;
		"N": glyph = 16'h2836;
		"O": glyph = 16'h003f;
		"P": glyph = 16'h00f3;
		"Q": glyph = 16'h203f;
		"R": glyph = 16'h20f3;
		"S": glyph = 16'h00ed;
		"T": glyph = 16'h0301;
		"U": glyph = 16'h003e;
		"V": glyph = 16'h1430;
		"W": glyph = 16'h2436;
		"X": glyph = 16'h3c00;
		"Y": glyph = 16'h1a00;
		"Z": glyph = 16'h1409;
		"'": glyph = 16'h1000;
		default: glyph = 0;
	endcase
endfunction

wire [15:0] bars = glyph(message[71 - row*8 -: 8]);
// Drive the physical O pins in the order expected by the board.
assign {o[12],o[15],o[10],o[7],o[8],o[9],o[11],o[6],
        o[13],o[3],o[14],o[0],o[1],o[2],o[4],o[5]} = bars;

endmodule
