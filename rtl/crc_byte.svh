// Reflected CRC-32, one byte per update.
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
