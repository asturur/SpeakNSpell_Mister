// Download the CD62190, then verify the bytes via the VSM's serial pin.
// The full image also contains the program and expanded PLAs. Check its
// transport CRC before handing the serial bus to the CD2801.
module grillo_vsm #(
	parameter [31:0] EXPECTED_CRC = 32'h63832002
) (
	input         clk,
	input         reset,
	input         ce_160k,
	input         download,
	input         wr,
	input  [26:0] addr,
	input   [7:0] data,
	input         m0, m1,
	input   [3:0] rom_add,
	output        serial,
	output reg    firmware = 0,
	output        busy,
	output reg    done,
	output reg    valid
);

localparam IDLE = 0, SYNC = 1, LOAD = 2, DUMMY = 3, READ = 4;
reg [2:0] state;
reg [2:0] nibble;
reg [16:0] bit_count;
reg [31:0] crc;
reg [14:0] length;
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

wire write_byte = download && wr && addr < 27'h4000;
assign busy = download || state != IDLE;

// Mega99 takes one command on each enabled clock. The initial transfer
// resets its address-load pointer even after an interrupted verification.
tms6100_vsm #(.vsm_size(16384)) vsm (
	.clk(clk), .reset(reset || download), .clk_en(transfer && !download && !reset),
	.m0(busy ? state != LOAD : m0), .m1(busy ? state == LOAD : m1),
	.add8(pins[3]), .add4(pins[2]), .add2(pins[1]), .add1(pins[0]),
	.data_out(serial),
	.wb_adr_i({4'b0,addr[13:0]}), .wb_dat_i(data), .wb_dat_o(),
	.wb_we_i(1'b1), .wb_sel_i(1'b1), .wb_stb_i(write_byte),
	.wb_cyc_i(write_byte), .wb_ack_o()
);

// Reflected CRC-32 consumes exactly the LSB-first stream from the VSM.
wire [31:0] next_crc = (crc >> 1) ^ ((serial ^ crc[0]) ? 32'hedb88320 : 32'd0);
always @(posedge clk) begin
	downloading <= download;
	done <= 0;
	sample_bit <= 0;
	// Retain a verified image across OSD resets. A new download
	// invalidates it immediately, even when aborted by reset.
	if (download) firmware <= 0;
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
			if (addr != {12'b0,length} || addr >= 27'h5980) bad <= 1;
			else length <= length + 1'b1;
		end
	end else if (downloading) begin
		bundle <= length == 15'h5980;
		if (bad || !(length == 15'h4000 ||
		             (length == 15'h5980 && ~image_crc == 32'h5814e52f))) done <= 1;
		else state <= SYNC;
	end else if (sample_bit) begin
		crc <= next_crc;
		bit_count <= bit_count + 1'b1;
		if (&bit_count) begin
			valid <= ~next_crc == EXPECTED_CRC;
			firmware <= bundle && ~next_crc == EXPECTED_CRC;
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
