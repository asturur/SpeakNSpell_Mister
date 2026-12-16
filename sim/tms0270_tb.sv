// Author: Andrea Bogazzi
// Synthetic program and PLA entries, loaded through the board's byte port.
module tms0270_tb;
reg clk = 0, reset = 1, ce = 0, wr = 0;
reg [14:0] addr;
reg [7:0] data;
reg [4:0] k = 0;
reg [3:0] ctl_in = 0;
wire [15:0] r, o;
wire [3:0] ctl;
wire pdc;
always #1 clk = ~clk;
tms0270 dut (.*);

task put(input [14:0] base, input [31:0] value, input integer count);
	integer j;
	begin
		wr = 1;
		for (j = 0; j < count; j = j+1) begin
			addr = base + j[14:0];
			data = value[8*j +: 8];
			@(negedge clk);
		end
		wr = 0;
	end
endtask

task decode(input [8:0] op, input [21:0] fixed);
	put(15'h5000 + {4'd0, op, 2'b00}, {10'd0, fixed}, 4);
endtask

task micro(input [5:0] index, input [21:0] gates);
	put(15'h5800 + {7'd0, index, 2'b00}, {10'd0, gates}, 4);
endtask

task restart;
	begin
		reset = 1;
		repeat (2) @(negedge clk);
		reset = 0;
		repeat (128) @(negedge clk);
	end
endtask

task tick;
	begin
		ce = 1;
		@(negedge clk);
		ce = 0;
		repeat (2) @(negedge clk);
	end
endtask

// The previous operation completes while this one is fetched.
task stage(input [8:0] op);
	begin
		if (dut.slot !== 0) $fatal(1, "fetch misaligned");
		put({3'b100, dut.pa, dut.pc, 1'b0}, {16'd0, op[7:0], 7'd0, op[8]}, 2);
	end
endtask

task issue(input [8:0] op);
	begin
		stage(op);
		repeat (6) tick();
	end
endtask

function automatic [8:0] load_a(input [3:0] value);
	load_a = {5'b00100, value[0], value[1], value[2], value[3]};
endfunction
function automatic [8:0] load_y(input [3:0] value);
	load_y = {5'b00101, value[0], value[1], value[2], value[3]};
endfunction

localparam [8:0] NOP = 0, KTA = 8, SETR = 13, RSTR = 14, XDA = 25,
                 SBIT = 'ha0, RBIT = 'ha4, TDO = 'hb0, SAL = 'hb1,
                 SBL = 'hb3, RETN = 'hb4, STORE_INC = 'hc0, READ = 'hc1,
                 CLEAR_STATUS = 'hc2, INC = 'hc3, SAVE_CARRY = 'hc4,
                 READ_CARRY = 'hc5, STORE = 'hc6, COMPARE = 'hc7,
                 SEAC = 'hc8, REAC = 'hc9, CONDITIONAL = 'hca;
localparam [21:0] DIRECT = 1<<6, AUTA = 1<<3, AUTY = 1<<2, CKP = 1<<6,
                  CIN = 1<<18, STO = 1<<19, C8 = 1<<15, ATN = 1<<9;
integer i;
reg [127:0] seen = 0;
initial begin
	@(negedge clk);
	for (i = 0; i < 64; i = i+1) put({8'hb2, i[5:0], 1'b0}, 32'ha500 + i, 2);
	for (i = 0; i < 16; i = i+1) begin
		decode(load_a(i[3:0]), 1);
		decode(load_y(i[3:0]), 2);
	end
	decode(NOP, 0);
	decode(KTA, DIRECT);
	decode(SETR, 1<<14);
	decode(RSTR, DIRECT);
	decode(XDA, DIRECT | (1<<12));
	decode(9'h080, 1<<7); // LDP 0
	decode(9'h091, 1<<20); // LDX 8
	decode(9'h09f, 1<<20); // LDX 15
	decode(SBIT, 1<<16);
	decode(RBIT, 1<<10);
	decode(TDO, 1<<17);
	decode(SAL, 1<<11);
	decode(SBL, 1<<8);
	decode(RETN, 1<<15);
	decode(STORE_INC, 3);
	decode(READ, 4);
	decode(CLEAR_STATUS, 5);
	decode(INC, 6);
	decode(SAVE_CARRY, 7);
	decode(READ_CARRY, 9);
	decode(STORE, 10);
	decode(COMPARE, 11);
	decode(SEAC, 1<<21);
	decode(REAC, 1<<13);
	decode(CONDITIONAL, 12);
	decode(9'h157, 0);
	decode(9'h187, 0);
	decode(9'h106, DIRECT);
	micro(0, 0);
	micro(1, CKP | AUTA);
	micro(2, CKP | AUTY);
	micro(3, STO | (1<<7) | CIN | AUTY);
	micro(4, (1<<8) | AUTA);
	micro(5, C8);
	micro(6, ATN | CIN | AUTA | C8);
	micro(7, 1<<5);
	micro(8, CKP | AUTA);
	micro(9, (1<<16) | AUTA);
	micro(10, STO);
	micro(11, (1<<14) | ATN | (1<<8));
	micro(12, 1<<17);
	micro(14, 1<<20);
	micro(25, STO | (1<<1) | AUTA);

	restart();
	for (i = 0; i < 128; i = i+1) begin
		if (seen[dut.pc] || dut.pa !== 15) $fatal(1, "PC sequence %d", i);
		seen[dut.pc] = 1;
		if (i == 4 && dut.pc !== 'h0f) $fatal(1, "TI Table IX-0 line 59");
		if (i == 25 && dut.pc !== 'h57) $fatal(1, "TI Table IX-0 line 80");
		issue(NOP);
	end
	if (!(&seen) || dut.pc !== 0) $fatal(1, "PC wrap");
	issue(9'h080);
	issue(CLEAR_STATUS);
	issue(9'h157);
	if (dut.pa !== 15 || dut.pc !== 7) $fatal(1, "untaken branch");
	issue(NOP);
	issue(9'h157);
	if (dut.pa !== 0 || dut.pc !== 'h57) $fatal(1, "0F to 57");
	restart();
	issue(9'h080);
	issue(9'h187);
	if (dut.pa !== 0 || dut.pc !== 7 || dut.pb !== 15) $fatal(1, "call");
	issue(SBL);
	issue(SAL);
	issue(9'h106);
	issue(RETN);
	if (dut.a !== 1 || dut.pa !== 15 || dut.pc !== 3 || dut.bl || dut.alu.add_latch)
		$fatal(1, "branch with ALU operation or return");
	$display("PASS TMS0270 feedback counter, branch, call and return");

	restart();
	issue(load_a(9));
	issue(STORE_INC);
	stage(NOP);
	repeat (2) tick();
	if (dut.y !== 0 || dut.alu.ram[0] !== 0) $fatal(1, "early store");
	tick();
	if (dut.y !== 0 || dut.alu.ram[0] !== 9) $fatal(1, "phi5 store");
	tick();
	if (dut.y !== 1) $fatal(1, "phi6 increment");
	restart();
	issue(load_a(9));
	issue(STORE);
	issue(COMPARE);
	issue(RBIT);
	if (dut.status !== 0) $fatal(1, "equal");
	issue(COMPARE);
	issue(READ);
	if (dut.status !== 1) $fatal(1, "unequal");
	issue(SBIT);
	if (dut.a !== 8) $fatal(1, "reset RAM bit");
	issue(READ);
	issue(XDA);
	if (dut.a !== 9) $fatal(1, "set RAM bit");
	issue(9'h091);
	if (dut.a !== 0) $fatal(1, "exchange old DAM");
	issue(READ);
	issue(9'h09f);
	if (dut.a !== 9) $fatal(1, "DAM write");
	issue(load_a(0));
	issue(READ);
	issue(NOP);
	if (dut.a !== 9) $fatal(1, "DAM mirror");
	issue(load_a(15));
	issue(INC);
	issue(SAVE_CARRY);
	if (dut.a !== 0 || dut.status !== 1) $fatal(1, "carry");
	issue(READ_CARRY);
	issue(NOP);
	if (dut.a !== 1) $fatal(1, "delayed end-around carry");
	restart();
	issue(load_a(5));
	issue(SEAC);
	issue(CONDITIONAL);
	issue(READ);
	issue(load_a(7));
	if (dut.a !== 0) $fatal(1, "CME should inhibit write");
	issue(SAL);
	issue(CONDITIONAL);
	issue(REAC);
	issue(READ);
	issue(READ_CARRY);
	if (dut.a !== 7) $fatal(1, "CME should enable write");
	issue(NOP);
	if (dut.a !== 0) $fatal(1, "reset end-around carry");
	$display("PASS TMS0270 RAM timing, DAM exchange, status and carry");

	restart();
	for (i = 0; i < 64; i = i+1) begin
		issue(load_a(i[3:0]));
		issue(TDO);
		issue(load_a({2'b11, i[5:4]}));
		issue(CLEAR_STATUS);
		issue(TDO);
		issue(NOP);
		if (o !== (16'ha500 | i[15:0])) $fatal(1, "TDO code %d", i);
	end
	k = 5'h10;
	issue(KTA);
	stage(NOP);
	tick();
	k = 9;
	repeat (5) tick();
	if (dut.a !== 15) $fatal(1, "K5 priority or sample time");
	issue(KTA);
	issue(load_y(10));
	issue(SETR);
	issue(load_y(12));
	if (dut.a !== 9 || pdc) $fatal(1, "keyboard or deselected PDC");
	ctl_in = 6;
	issue(SETR);
	issue(KTA);
	if (!pdc || ctl !== 0) $fatal(1, "speech select");
	issue(load_y(11));
	if (dut.a !== 6) $fatal(1, "CTL input");
	issue(SETR);
	issue(load_a(3));
	issue(KTA);
	if (ctl !== 3 || dut.pins !== 3) $fatal(1, "CTL output");
	issue(load_a(0));
	issue(TDO);
	issue(CLEAR_STATUS);
	issue(TDO);
	issue(load_y(12));
	if (o !== 16'ha53f) $fatal(1, "display changed while speech selected");
	issue(RSTR);
	issue(NOP);
	if (o !== 16'ha500 || pdc || ctl !== 0 || dut.pins !== 9) $fatal(1, "speech release");
	$display("PASS TMS0270 all 64 TDO codes, keyboard, CTL and PDC");
	$finish;
end
endmodule
