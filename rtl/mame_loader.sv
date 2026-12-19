// SPDX-License-Identifier: GPL-3.0-or-later
// Author: Andrea Bogazzi

// The panel starts a new selection. MiSTer skips missing f1 entries but
// preserves their positions in the high byte of the file index.
module mame_loader (
    input             clk,
    input             ioctl_download, ioctl_wr,
    input      [15:0] ioctl_index,
    input      [26:0] ioctl_addr,
    input       [7:0] ioctl_dout,
    output            ioctl_wait,
    output            panel_download, cart_download, download,
    output      [2:0] machine,
    output            wr,
    output     [26:0] addr,
    output      [7:0] data
);

localparam [2:0] GRILLO = 0, DICTEE = 1, SPELL = 2, READ_UNIT = 3, MATH = 4,
                 SPANISH = 5, SPELL_US81 = 6, SPELL_UK81 = 7;
localparam [5:0] VOICE = 1, SECOND = 2, PROGRAM = 4, INSTR = 8, MICRO = 16, OUTPLA = 32;
wire [7:0] slot = ioctl_index[7:0];
wire [7:0] part = ioctl_index[15:8];
wire panel_slot = slot == 1 || slot == 3 || slot == 4;
reg loading = 0;
reg [5:0] loaded = 0;
reg [5:0] pla_bank;
wire complete, pla_wr, pla_last;
assign panel_download = ioctl_download && panel_slot && part == 0;
assign download = panel_download || loading;
assign cart_download = !download && ioctl_download && ioctl_index[5:0] == 2;

// The four-byte panel header identifies the set even when a merged ZIP
// contains all the machines and several of them share the same artwork.
reg [23:0] signature;
reg [3:0] model = 0;
always @(posedge clk) begin
    if (panel_download && ioctl_wr) begin
        if (ioctl_addr == 0) model <= 0;
        if (ioctl_addr < 3) signature <= {signature[15:0], ioctl_dout};
        if (ioctl_addr == 3 && signature == "SN2" && ioctl_dout <= 14)
            model <= ioctl_dout[3:0];
    end
end

// The first 38 F1 entries define chip numbers. Zero means no second VSM.
// F3 uses the same order as F1 for all 25 Speak & Spell chips.
reg [32:0] profile;
wire [5:0] voice0, voice1, program_id, micro_id, output_id;
assign {machine, voice0, voice1, program_id, micro_id, output_id} = profile;
always @* begin
    case (model)
        //            board      VSM0  VSM1  CPU   micro output
         1: profile = {GRILLO,     6'd1,  6'd0,  6'd19, 6'd21, 6'd23};
         2: profile = {DICTEE,     6'd2,  6'd0,  6'd19, 6'd21, 6'd23};
         3: profile = {SPELL,      6'd3,  6'd10, 6'd15, 6'd22, 6'd23}; // US 1980
         4: profile = {SPELL,      6'd4,  6'd11, 6'd15, 6'd22, 6'd23}; // Japan
         5: profile = {SPELL,      6'd5,  6'd12, 6'd16, 6'd22, 6'd24}; // US 1978
         6: profile = {SPELL,      6'd6,  6'd13, 6'd16, 6'd22, 6'd24}; // UK 1978
         7: profile = {SPELL_US81, 6'd7,  6'd0,  6'd15, 6'd22, 6'd23};
         8: profile = {SPELL_UK81, 6'd8,  6'd0,  6'd15, 6'd22, 6'd23};
         9: profile = {SPANISH,    6'd9,  6'd14, 6'd18, 6'd22, 6'd25};
        10: profile = {SPELL,      6'd5,  6'd12, 6'd17, 6'd22, 6'd24}; // Patent
        11: profile = {READ_UNIT,  6'd26, 6'd29, 6'd32, 6'd21, 6'd36};
        12: profile = {MATH,       6'd27, 6'd30, 6'd33, 6'd21, 6'd37}; // 1980
        13: profile = {MATH,       6'd28, 6'd31, 6'd34, 6'd21, 6'd38}; // 1984
        14: profile = {MATH,       6'd27, 6'd30, 6'd35, 6'd21, 6'd37}; // Patent
        default: profile = 0;
    endcase
end

// Parent and merged member paths can refer to the same chip under
// different names. Keep the two families' shared PLAs independent.
wire spelling = model >= 1 && model <= 10;
wire math = machine == MATH;
reg [5:0] chip;
always @* begin
    chip = 0;
    case (slot)
        1: case (part)
            39: chip = 23; // CD2702 output matches TMC271H
            40: if (spelling) chip = 20;
            41: if (spelling) chip = 22;
            42: if (spelling) chip = 23;
            43: if (spelling) chip = 15;
            44: if (math) chip = 20;
            45: if (math) chip = 21;
            46: if (math) chip = 37;
            47: if (math) chip = 27;
            48: if (math) chip = 30;
            default: if (part <= 38) chip = part[5:0];
        endcase
        3: if (spelling && part <= 25) chip = part[5:0];
        // F4 starts with chips 26-38 in the same order as F1.
        4: case (part)
            14: if (math) chip = 20;
            15: if (math) chip = 21;
            16: if (machine == READ_UNIT) chip = 20;
            17: if (machine == READ_UNIT) chip = 21;
            default: if (part >= 1 && part <= 13) chip = part[5:0] + 6'd25;
        endcase
        default: chip = 0;
    endcase
end

reg [5:0] bank;
always @* begin
    bank = 0;
    if (chip != 0 && model != 0) begin
        if (chip == voice0) bank = VOICE;
        if (chip == voice1) bank = SECOND;
        if (chip == program_id) bank = PROGRAM;
        if (chip == 20) bank = INSTR;
        if (chip == micro_id) bank = MICRO;
        if (chip == output_id) bank = OUTPLA;
    end
end

always @(posedge clk) begin
    if (panel_download) begin
        loaded <= 0;
        loading <= 1;
    end else if (loading) begin
        if (complete) loaded <= loaded | bank;
        if (pla_last) loaded <= loaded | pla_bank;
        if (&(loaded | (voice1 == 0 ? SECOND : 6'd0))) loading <= 0;
    end
end

wire accept = loading && ioctl_download && (loaded & bank) == 0;
wire pla_download = accept && |bank[5:3];
always @(posedge clk) if (pla_download) pla_bank <= bank;
wire [15:0] pla_addr;
wire [7:0] pla_data;
pla_loader decoder(
    .clk        ( clk            ),
    .download   ( pla_download   ),
    .wr         ( ioctl_wr       ),
    .data       ( ioctl_dout     ),
    .micro      ( bank == MICRO  ),
    .outpla     ( bank == OUTPLA ),
    .busy       ( ioctl_wait     ),
    .write_byte ( pla_wr         ),
    .last       ( pla_last       ),
    .addr       ( pla_addr       ),
    .value      ( pla_data       )
);

wire [26:0] base = bank == PROGRAM ? 27'h4000 : bank == SECOND ? 27'h5980 : 0;
wire [26:0] size = bank == PROGRAM || chip == 31 ? 27'h1000 : 27'h4000;
wire raw_wr = accept && ioctl_wr && |bank[2:0] && ioctl_addr < size;
assign complete = raw_wr && ioctl_addr == size - 1'd1;
assign wr = pla_wr || raw_wr || (cart_download && ioctl_wr);
assign addr = pla_wr ? {11'd0, pla_addr} : cart_download ? ioctl_addr : base + ioctl_addr;
assign data = pla_wr ? pla_data : ioctl_dout;

endmodule
