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
wire panel_slot = slot == 1 || (slot >= 3 && slot <= 7);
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

// Each row gives the picker slot, the first part in the machine ZIP,
// then the six part numbers in the parent ZIP. A zero VSM1 means
// the machine has a single voice chip.
reg [40:0] profile;
wire [2:0] picker;
wire [4:0] first, program_id, instr_id, micro_id, output_id, voice0, voice1;
assign {machine, picker, first, program_id, instr_id, micro_id, output_id, voice0, voice1} = profile;
always @* begin
    case (model)
        //            board       slot  first  CPU    instr  micro  out    VSM0   VSM1
         1: profile = {GRILLO,     3'd1,  5'd01, 5'd11, 5'd12, 5'd13, 5'd14, 5'd15, 5'd00}; // snspellit
         2: profile = {DICTEE,     3'd1,  5'd06, 5'd11, 5'd12, 5'd13, 5'd14, 5'd16, 5'd00}; // snspellfr
         3: profile = {SPELL,      3'd4,  5'd01, 5'd01, 5'd02, 5'd03, 5'd04, 5'd05, 5'd06}; // snspell
         4: profile = {SPELL,      3'd4,  5'd07, 5'd01, 5'd02, 5'd03, 5'd04, 5'd23, 5'd24}; // snspelljp
         5: profile = {SPELL,      3'd3,  5'd01, 5'd13, 5'd14, 5'd15, 5'd16, 5'd17, 5'd18}; // snspellua
         6: profile = {SPELL,      3'd3,  5'd07, 5'd13, 5'd14, 5'd15, 5'd16, 5'd19, 5'd20}; // snspelluk
         7: profile = {SPELL_US81, 3'd4,  5'd13, 5'd01, 5'd02, 5'd03, 5'd04, 5'd25, 5'd00}; // snspellub
         8: profile = {SPELL_UK81, 3'd4,  5'd18, 5'd01, 5'd02, 5'd03, 5'd04, 5'd26, 5'd00}; // snspelluka
         9: profile = {SPANISH,    3'd5,  5'd01, 5'd13, 5'd14, 5'd15, 5'd16, 5'd17, 5'd18}; // snspellsp
        10: profile = {SPELL,      3'd5,  5'd07, 5'd19, 5'd14, 5'd15, 5'd20, 5'd21, 5'd22}; // snspellp
        11: profile = {READ_UNIT,  3'd7,  5'd01, 5'd01, 5'd02, 5'd03, 5'd04, 5'd05, 5'd06}; // snread
        12: profile = {MATH,       3'd6,  5'd01, 5'd01, 5'd02, 5'd03, 5'd04, 5'd05, 5'd06}; // snmath
        13: profile = {MATH,       3'd6,  5'd07, 5'd19, 5'd02, 5'd03, 5'd20, 5'd21, 5'd22}; // snmatha
        14: profile = {MATH,       3'd6,  5'd13, 5'd23, 5'd02, 5'd03, 5'd04, 5'd05, 5'd06}; // snmathp
        default: profile = 0;
    endcase
end

reg [5:0] bank;
always @* begin
    bank = 0;
    if (model != 0 && slot == {5'd0, picker} && part != 0 && part <= 31) begin
        case (part[4:0] - first)
            0: bank = PROGRAM;
            1: bank = INSTR;
            2: bank = MICRO;
            3: bank = OUTPLA;
            4: bank = VOICE;
            5: if (voice1 != 0) bank = SECOND;
            default: bank = 0;
        endcase
        if (part[4:0] == program_id) bank = PROGRAM;
        if (part[4:0] == instr_id)   bank = INSTR;
        if (part[4:0] == micro_id)   bank = MICRO;
        if (part[4:0] == output_id)  bank = OUTPLA;
        if (part[4:0] == voice0)     bank = VOICE;
        if (part[4:0] == voice1)     bank = SECOND;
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
wire [26:0] size = bank == PROGRAM || (model == 13 && bank == SECOND) ? 27'h1000 : 27'h4000;
wire raw_wr = accept && ioctl_wr && |bank[2:0] && ioctl_addr < size;
assign complete = raw_wr && ioctl_addr == size - 1'd1;
assign wr = pla_wr || raw_wr || (cart_download && ioctl_wr);
assign addr = pla_wr ? {11'd0, pla_addr} : cart_download ? ioctl_addr : base + ioctl_addr;
assign data = pla_wr ? pla_data : ioctl_dout;

endmodule
