// Author: Andrea Bogazzi

// PDC captures the CTL bus. The ROM accepts a command on a T boundary
// and drives the returned bit during the following period.
module tms51xx_ctrl (
	input        clk, reset, ce, rise, tick,
	input        pdc, cs,
	input  [3:0] ctl,
	output [3:0] ctl_out, ctl_oe,
	input        talk_status, frame_read, data_bit,
	output reg   m0, m1,
	output reg [3:0] rom_add,
	output       clear, speak,
	output reg   slow
);
localparam [2:0] RESET = 0, LOAD_ADDR = 1, OUTPUT_DATA = 2, SPEAK_SLOW = 3,
                 READ_BIT = 4, SPEAK = 5, BRANCH = 6, TEST_TALK = 7;

typedef enum logic [2:0] {COMMAND, ADDRESS, WAIT_STATUS, STATUS, WAIT_DATA, DATA} bus_t;
bus_t bus;
reg previous_pdc, pending, dummy, returning;
reg do_clear, do_speak, do_read;
reg [3:0] latch, buffer_bits;
reg [2:0] turnaround;
reg [3:0] drive;
wire strobe = cs && pdc && !previous_pdc;
wire [2:0] op = latch[3:1];
wire command = pending && bus == COMMAND;
wire start = command && (op == SPEAK || op == SPEAK_SLOW);
wire branch = command && op == BRANCH;
wire read_bit = command && op == READ_BIT;
wire discard = dummy && (start || read_bit || (command && op == RESET));

assign clear = tick && do_clear;
assign speak = tick && do_speak;

// TI TMS5100 Fig. 3. Five oscillator periods from PDC rising to
// bus turnaround. TEST TALK drives CTL1 alone, OUTPUT drives all four.
assign ctl_oe = cs ? drive : 4'd0;
assign ctl_out = drive[3] ? buffer_bits : drive[0] ? {3'b0, talk_status} : ctl;
always @(posedge clk) begin
	if (reset) begin
		turnaround <= 0;
		drive <= 0;
	end else if (strobe) begin
		turnaround <= 5;
	end else if (ce && turnaround != 0) begin
		turnaround <= turnaround - 1'b1;
		if (turnaround == 1) begin
			case (bus)
				STATUS: drive <= 4'h1;
				DATA: drive <= 4'hf;
				default: drive <= 0;
			endcase
		end
	end
end

always @(posedge clk) begin
	if (reset) begin
		previous_pdc <= 0;
		pending <= 0;
		latch <= 0;
		bus <= COMMAND;
		buffer_bits <= 0;
		dummy <= 0;
		returning <= 0;
		do_read <= 0;
		do_clear <= 0;
		do_speak <= 0;
		slow <= 0;
		m0 <= 0;
		m1 <= 0;
		rom_add <= 0;
	end else begin
		if (tick) begin
			returning <= do_read;
			if (returning) buffer_bits <= {data_bit, buffer_bits[3:1]};
		end
		if (rise) begin
			m0 <= frame_read || branch || read_bit || discard;
			m1 <= (pending && bus == ADDRESS) || branch;
			rom_add <= latch;
			do_read <= read_bit && !dummy;
			do_clear <= command && op == RESET;
			do_speak <= start;
			slow <= op == SPEAK_SLOW;
			if (pending) begin
				pending <= 0;
				case (bus)
					ADDRESS: begin
						dummy <= 1;
						bus <= COMMAND;
					end
					WAIT_STATUS: bus <= STATUS;
					WAIT_DATA: bus <= DATA;
					STATUS, DATA: bus <= COMMAND;
					default: case (op)
						LOAD_ADDR: bus <= ADDRESS;
						OUTPUT_DATA: bus <= WAIT_DATA;
						TEST_TALK: bus <= WAIT_STATUS;
						default: dummy <= 0;
					endcase
				endcase
			end
		end
		previous_pdc <= pdc;
		if (strobe) begin
			pending <= 1;
			latch <= ctl;
		end
	end
end
endmodule
