module grillo_vsm (
	input         clk,
	input         reset,
	input         two_banks,
	input         download, cart_download,
	input         wr,
	input  [26:0] addr,
	input   [7:0] data,
	input         m0, m1,
	input   [3:0] rom_add,
	output        serial
);

// The optional second VSM follows the PLAs in the file and maps at 0x4000.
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

tms6100_vsm #(.vsm_size(49152)) vsm (
	.banks({1'b0, cart_present, two_banks, 1'b1}),
	.clk(clk), .reset(reset || download || cart_download),
	.clk_en(m0 || m1), .m0(m0), .m1(m1),
	.add8(rom_add[3]), .add4(rom_add[2]), .add2(rom_add[1]), .add1(rom_add[0]),
	.data_out(serial),
	.wb_adr_i(cart_write ? {4'b0010, addr[13:0]} : {3'b0, vsm_addr}), .wb_dat_i(data), .wb_dat_o(),
	.wb_we_i(1'b1), .wb_sel_i(1'b1), .wb_stb_i(write_byte || cart_write),
	.wb_cyc_i(write_byte || cart_write), .wb_ack_o()
);

endmodule
