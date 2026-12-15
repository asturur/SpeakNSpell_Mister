// Download one or two speech ROMs, then verify the bytes via the VSM's serial pin.
// The full image also contains the program and expanded PLAs. Check its
// transport CRC before handing the serial bus to the synthesizer.
module grillo_vsm #(
	parameter [31:0] EXPECTED_CRC = 32'h63832002,
	parameter [31:0] IT_IMAGE_CRC = 32'h5814e52f
) (
	input         clk,
	input         reset,
	input         ce_160k,
	input         download, cart_download,
	input         wr,
	input  [26:0] addr,
	input   [7:0] data,
	input         m0, m1,
	input   [3:0] rom_add,
	output        serial,
	output reg    firmware = 0,
	output reg    english = 0,
	output        eight_digits, read_mode, math_mode,
	output        busy,
	output reg    done,
	output reg    valid
);

localparam IDLE = 0, SYNC = 1, LOAD = 2, DUMMY = 3, READ = 4;
reg [2:0] state;
reg [2:0] nibble;
reg [17:0] bit_count;
reg [31:0] crc;
reg [15:0] length;
reg downloading, bad, sample_bit;
reg [31:0] image_crc;
reg bundle;
wire [3:0] pins = busy ? 4'b0 : rom_add;
wire transfer = busy ? ce_160k : firmware && (m0 || m1);

`include "rtl/crc_byte.svh"

// Preserve the Italian image layout. The second 16 KiB speech ROM
// follows the program and PLAs in the file but is adjacent on the bus.
wire second = addr >= 27'h5980 && addr < 27'h9980;
wire write_byte = download && wr && (addr < 27'h4000 || second);
wire [14:0] vsm_addr = second ? addr[14:0] - 15'h1980 : addr[14:0];
// Keep comparisons explicit. Quartus 17's state-table elaborator crashes
// on a 32-bit case selecting a CRC followed by a conditional comparison.
wire us78 = ~image_crc == 32'hedb15132;
wire uk78 = ~image_crc == 32'hb7ff4e95;
wire us80 = ~image_crc == 32'hed8a4b1b;
wire jp80 = ~image_crc == 32'hb60f056b;
wire english_image = length == 16'h9980 && (us78 || uk78 || us80 || jp80);
wire fr_image = length == 16'h5980 && ~image_crc == 32'h78f1e05b;
wire it_image = length == 16'h5980 && ~image_crc == IT_IMAGE_CRC;
wire read80 = length == 16'h9980 && ~image_crc == 32'h78d40330;
wire math80 = length == 16'h9980 && ~image_crc == 32'hf1a94c7c;
wire math84 = length == 16'h9980 && ~image_crc == 32'h85b360a4;
wire two_banks = length == 16'h9980;
assign math_mode = firmware && (math80 || math84);
assign read_mode = firmware && read80;
// France shares the Italian CD2801 and one VSM, but has the eight-grid display.
wire known_image = it_image || fr_image || english_image || read80 || math80 || math84;
assign eight_digits = firmware && (english || fr_image);

// Slot 2 replaces only the module at 8000-bfff. Mount after the last
// consecutive byte. A new base firmware ejects the previous module.
reg [14:0] cart_length;
reg cart_bad, cart_loading;
reg cart_present = 0;
wire cart_write = cart_download && firmware && !math_mode && wr && addr < 27'h4000;
always @(posedge clk) begin
	cart_loading <= cart_download && !reset;
	if (download || cart_download) cart_present <= 0;
	else if (cart_loading && !reset)
		cart_present <= firmware && !math_mode && !cart_bad && cart_length == 15'h4000;
	if (cart_download) begin
		if (!cart_loading) begin
			cart_length <= wr ? 1 : 0;
			cart_bad <= wr && addr != 0;
		end else if (wr) begin
			if (addr != {12'b0,cart_length} || addr >= 27'h4000) cart_bad <= 1;
			else cart_length <= cart_length + 1'b1;
		end
	end
end

assign busy = download || state != IDLE;

// Mega99 takes one command on each enabled clock. The initial transfer
// resets its address-load pointer even after an interrupted verification.
tms6100_vsm #(.vsm_size(49152)) vsm (
	.banks({1'b0,cart_present,two_banks,1'b1}),
	.clk(clk), .reset(reset || download || cart_download),
	.clk_en(transfer && !download && !cart_download && !reset),
	.m0(busy ? state != LOAD : m0), .m1(busy ? state == LOAD : m1),
	.add8(pins[3]), .add4(pins[2]), .add2(pins[1]), .add1(pins[0]),
	.data_out(serial),
	.wb_adr_i(cart_write ? {4'b0010,addr[13:0]} : {3'b0,vsm_addr}), .wb_dat_i(data), .wb_dat_o(),
	.wb_we_i(1'b1), .wb_sel_i(1'b1), .wb_stb_i(write_byte || cart_write),
	.wb_cyc_i(write_byte || cart_write), .wb_ack_o()
);

// Reflected CRC-32 consumes exactly the LSB-first stream from the VSM.
wire [31:0] next_crc = (crc >> 1) ^ ((serial ^ crc[0]) ? 32'hedb88320 : 32'd0);
wire crc_ok = (!two_banks && !fr_image && ~next_crc == EXPECTED_CRC) ||
              (fr_image && ~next_crc == 32'h181a239e) ||
              (read80 && ~next_crc == 32'ha956e1f5) ||
              (math80 && ~next_crc == 32'h6c999eac) ||
              (math84 && ~next_crc == 32'h782c1d07) ||
              (english && ((us78 && ~next_crc == 32'hce1e36a1) ||
                           (uk78 && ~next_crc == 32'he794d63f) ||
                           (us80 && ~next_crc == 32'h5a5bf3a7) ||
                           (jp80 && ~next_crc == 32'hc554f496)));
always @(posedge clk) begin
	downloading <= download;
	done <= 0;
	sample_bit <= 0;
	// Retain a verified image across OSD resets. A new download
	// invalidates it immediately, even when aborted by reset.
	if (download) begin
		firmware <= 0;
		english <= 0;
	end
	if (reset) begin
		state <= IDLE;
		valid <= 0;
		downloading <= 0;
	end else if (download) begin
		state <= IDLE;
		valid <= 0;
		if (!downloading) begin
			image_crc <= wr ? crc_byte('1,data) : '1;
			length <= wr ? 1 : 0;
			bad <= wr && addr != 0;
		end else if (wr) begin
			image_crc <= crc_byte(image_crc,data);
			if (addr != {11'b0,length} || addr >= 27'h9980) bad <= 1;
			else length <= length + 1'b1;
		end
	end else if (downloading) begin
		bundle <= known_image;
		english <= !bad && english_image;
		if (bad || !(length == 16'h4000 || known_image)) done <= 1;
		else state <= SYNC;
	end else if (sample_bit) begin
		crc <= next_crc;
		bit_count <= bit_count + 1'b1;
		if (&bit_count[16:0] && (!two_banks || bit_count[17])) begin
			valid <= crc_ok;
			firmware <= bundle && crc_ok;
			done <= 1;
			state <= IDLE;
		end
	end else if (ce_160k) begin
		case (state)
			SYNC: begin
				nibble <= 0;
				state <= LOAD;
			end
			LOAD: begin
				nibble <= nibble + 1'b1;
				if (nibble == 4) state <= DUMMY;
			end
			DUMMY: begin
				crc <= '1;
				bit_count <= 0;
				state <= READ;
			end
			READ: sample_bit <= 1;
			default: state <= IDLE;
		endcase
	end
end

endmodule
