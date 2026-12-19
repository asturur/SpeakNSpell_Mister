module grillo_vsm (
	input         clk,
	input         reset,
	input         two_banks,
	input         download, cart_download,
	input         wr,
	input  [26:0] addr,
	input   [7:0] data,
	input         rise, fall, m0, m1,
	input   [3:0] rom_add,
	output        serial
);

// The optional second VSM uses the loader window at 0x5980 and maps at 0x4000.
wire second = addr >= 27'h5980 && addr < 27'h9980;
wire write_byte = download && wr && (addr < 27'h4000 || second);
wire [14:0] vsm_addr = second ? addr[14:0] - 15'h1980 : addr[14:0];

// A new firmware download ejects the module at 8000-bfff.
reg cart_present = 0;
wire cart_write = cart_download && wr && addr < 27'h4000;
always @(posedge clk) begin
	if (download) cart_present <= 0;
	else if (cart_write) cart_present <= 1;
end

wire [15:0] banks = {13'd0, cart_present, two_banks, 1'b1};
wire [15:0] write_addr = cart_write ? {2'b10, addr[13:0]} : {1'b0, vsm_addr};
wire [17:0] read_addr;
wire read_byte;
reg [7:0] rom [0:49151];
reg [7:0] q;

// The 1984 Math CD2614 uses only 12 address bits. A full-size second
// chip continues writing past 4 KiB and restores the upper address bits.
reg mirror = 0;
always @(posedge clk) if (write_byte) begin
	if (addr == 27'h5980) mirror <= 1;
	if (addr == 27'h6980) mirror <= 0;
end

wire [15:0] physical = mirror && read_addr[15:14] == 1 ?
                       {4'h4, read_addr[11:0]} : read_addr[15:0];
always @(posedge clk) begin
	if (write_byte || cart_write) rom[write_addr] <= data;
	if (read_byte) q <= rom[physical];
end

wire [3:0] data_out, data_oe;
assign serial = data_oe[3] ? data_out[3] : 1'b1;

tms6100 vsm(
    .clk      ( clk                                ),
    .reset    ( reset || download || cart_download ),
    .rise     ( rise                               ),
    .fall     ( fall                               ),
    .m0       ( m0                                 ),
    .m1       ( m1                                 ),
    .add      ( rom_add                            ),
    .cs_n     ( 1'b0                               ),
    .data_out ( data_out                           ),
    .data_oe  ( data_oe                            ),
    .banks    ( banks                              ),
    .rom_read ( read_byte                          ),
    .rom_addr ( read_addr                          ),
    .rom_data ( q                                  )
);
endmodule
