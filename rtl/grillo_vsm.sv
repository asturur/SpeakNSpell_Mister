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

function automatic [31:0] crc_byte(input [31:0] prev, input [7:0] byte_in);
	integer i;
	reg [31:0] c;
	begin
		c = prev ^ {24'b0,byte_in};
		for (i = 0; i < 8; i = i+1)
			c = (c >> 1) ^ (c[0] ? 32'hedb88320 : 32'd0);
		crc_byte = c;
	end
endfunction

// Preserve the Italian image layout. The second 16 KiB speech ROM
// follows the program and PLAs in the file but is adjacent on the bus.
wire second = addr >= 27'h5980 && addr < 27'h9980;
wire write_byte = download && wr && (addr < 27'h4000 || second);
wire [14:0] vsm_addr = second ? addr[14:0] - 15'h1980 : addr[14:0];
// Pair each transport checksum with the expected serial stream.
reg [31:0] speech_crc;
always @* begin
	case (~image_crc)
		32'hedb15132: speech_crc = 32'hce1e36a1; // 1978 US
		32'hb7ff4e95: speech_crc = 32'he794d63f; // 1978 UK
		32'hed8a4b1b: speech_crc = 32'h5a5bf3a7; // 1980 US
		default: speech_crc = 0;
	endcase
end
wire english_image = length == 16'h9980 && speech_crc != 0;
wire it_image = length == 16'h5980 && ~image_crc == IT_IMAGE_CRC;
// Slot 2 replaces only the module at 8000-bfff. Mount after the last
// consecutive byte. A new base firmware ejects the previous module.
reg [14:0] cart_length;
reg cart_bad, cart_loading;
reg cart_present = 0;
wire cart_write = cart_download && firmware && wr && addr < 27'h4000;
always @(posedge clk) begin
	cart_loading <= cart_download && !reset;
	if (download || cart_download) cart_present <= 0;
	else if (cart_loading && !reset)
		cart_present <= firmware && !cart_bad && cart_length == 15'h4000;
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
	.banks({1'b0,cart_present,english,1'b1}),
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
wire crc_ok = ~next_crc == (english ? speech_crc : EXPECTED_CRC);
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
		bundle <= it_image || english_image;
		english <= !bad && english_image;
		if (bad || !(length == 16'h4000 || it_image || english_image)) done <= 1;
		else state <= SYNC;
	end else if (sample_bit) begin
		crc <= next_crc;
		bit_count <= bit_count + 1'b1;
		if (&bit_count[16:0] && (!english || bit_count[17])) begin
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
