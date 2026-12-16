// Author: Andrea Bogazzi

// TMS6100, one-bit serial mode. One sequencer serves the ROMs on the
// shared bus. The upper four address bits select a 16 KiB mask ROM.
module tms6100 (
	input             clk, reset, rise, fall,
	input             m0, m1,
	input       [3:0] add,
	output reg        serial,

	input      [15:0] banks,
	output            rom_read,
	output reg [17:0] rom_addr,
	input       [7:0] rom_data
);

localparam [1:0] TB = 1, LA = 2, RB = 3;
wire [1:0] mode = {m1, m0};
reg [1:0] last_mode, last_cmd;
wire strobe = |(mode & ~last_mode);
wire load_addr = strobe && mode == LA;
wire transfer = strobe && mode == TB;
wire dummy = last_cmd == LA;

// US 4,189,779 Table XI. The eight-state Johnson counter is shared by
// address loads and serial transfers. State 0001 clocks out bit eight.
reg [3:0] count;
wire [3:0] next_count = {~count[0], count[3:1]};
wire branch = strobe && mode == RB && (dummy || (last_cmd == TB && count == 0));
wire first_bit = transfer && !dummy && count == 0;
reg [17:0] address;
reg [7:0] sense, shift;

// Tables XII-XIII. A ROM access takes eight steps of two clocks each.
// A branch adds three accesses before the normal read at the target.
typedef enum logic [1:0] {LOW = 2'b11, HIGH = 2'b01, REDIRECT = 2'b00, FETCH = 2'b10} access_t;
access_t access;
reg busy;
reg [3:0] phase;
reg [13:0] pointer;
reg [7:0] pair_shift;
wire selected = banks[rom_addr[17:14]];
assign rom_read = rise && busy && phase == 0 && access != REDIRECT && selected;

always @(posedge clk) begin
	if (reset) begin
		last_mode <= 0;
		last_cmd <= 0;
		count <= 0;
		address <= 0;
		shift <= 8'hff;
		serial <= 1;
	end else if (fall) begin
		last_mode <= mode;
		if (strobe) last_cmd <= mode;
		if (load_addr) begin
			if (last_cmd != LA) begin
				address[3:0] <= add;
				count <= 0;
			end else begin
				case (count)
					4'h0: address[7:4] <= add;
					4'h8: address[11:8] <= add;
					4'hc: address[15:12] <= add;
					4'he: address[17:16] <= add[1:0];
					default: ;
				endcase
				count <= next_count;
			end
		end else if (branch || (transfer && dummy)) begin
			count <= 0;
		end else if (transfer) begin
			shift <= first_bit ? sense : {1'b0, shift[7:1]};
			count <= next_count;
			if (count == 1) address <= address + 1'b1;
		end else if (busy && access == REDIRECT && phase == 15) begin
			address <= {rom_addr[17:14], pointer};
		end
	end else if (rise) begin
		serial <= shift[0];
	end
end

// The first bit frees the sense latch for a read of the following
// byte. A partial LA must still see the current byte until TB8.
always @(posedge clk) begin
	if (reset) begin
		busy <= 0;
		access <= FETCH;
		phase <= 0;
		rom_addr <= 0;
		sense <= 8'hff;
		pair_shift <= 0;
		pointer <= 0;
	end else if (fall) begin
		if (load_addr) begin
			busy <= 0;
		end else if (branch || (transfer && dummy) || first_bit) begin
			busy <= 1;
			phase <= 0;
			if (branch) access <= LOW;
			else access <= FETCH;
			rom_addr <= first_bit ? address + 1'b1 : address;
		end else if (busy) begin
			phase <= phase + 1'b1;
			if (phase == 12 && access != REDIRECT)
				sense <= selected ? rom_data : 8'hff;

			// Shift four low pairs, then three high pairs into A0-A13.
			if (access == HIGH || access == REDIRECT) begin
				if (phase == 0) pair_shift <= sense;
				if (phase == 2 || phase == 4 || phase == 6 || (phase == 8 && access == HIGH)) begin
					pointer <= {pair_shift[1:0], pointer[13:2]};
					pair_shift <= {2'b0, pair_shift[7:2]};
				end
			end
			if (phase == 15) begin
				case (access)
					LOW: begin
						rom_addr <= rom_addr + 1'b1;
						access <= HIGH;
					end
					HIGH: access <= REDIRECT;
					REDIRECT: begin
						rom_addr[13:0] <= pointer;
						access <= FETCH;
					end
					FETCH: busy <= 0;
				endcase
			end
		end
	end
end
endmodule
