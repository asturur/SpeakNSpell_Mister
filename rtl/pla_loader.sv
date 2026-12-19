// SPDX-License-Identifier: GPL-3.0-or-later
// Author: Andrea Bogazzi

// Expand a TMS0270 Berkeley PLA after its last character. A product term
// matches every address whose care bits equal the input pattern.
module pla_loader (
    input             clk,
    input             download, wr,
    input       [7:0] data,
    input             micro, outpla,
    output            busy, write_byte, last,
    output reg [15:0] addr,
    output      [7:0] value
);

reg [39:0] terms [0:63];
reg [6:0] count = 0;
reg [8:0] mask, pattern;
reg [21:0] bits;
reg [4:0] column;
reg skip;
reg receiving = 0;
reg is_micro, is_output;

wire newline = data == 10 || data == 13;
wire space_char = data == " " || data == 9;
wire [4:0] inputs = micro || outpla ? 6 : 9;
wire [4:0] columns = inputs + (outpla ? 16 : 22);
wire [3:0] pin = micro ? 4'd5 - column[3:0] : column[3:0];
wire [4:0] bit_no = column - inputs;

// MAME's dumps use column zero for bit zero except on microcode inputs.
// Ignore directive and comment lines, including trailing comments.
always @(posedge clk) begin
    receiving <= download;
    if (download) begin
        is_micro <= micro;
        is_output <= outpla;
    end
    if (!download || !receiving) begin
        column <= 0;
        skip <= 0;
        mask <= 0;
        pattern <= 0;
        bits <= 0;
    end
    if (last) count <= 0;
    if (download && wr) begin
        if (newline) begin
            skip <= 0;
            column <= 0;
        end else if (data == "#" || data == ".") skip <= 1;
        else if (!skip && !space_char && column < columns) begin
            column <= column + 1'd1;
            if (column < inputs) begin
                mask[pin] <= data != "-";
                pattern[pin] <= data == "1";
            end else if (column == columns - 1'd1) begin
                if (!count[6]) begin
                    terms[count[5:0]] <= {mask, pattern, bits | ({21'd0, data == "1"} << bit_no)};
                    count <= count + 1'd1;
                end
                bits <= 0;
            end else bits[bit_no] <= data == "1";
        end
    end
end

localparam IDLE = 0, FETCH = 1, MATCH = 2, EMIT = 3;
reg [1:0] state = IDLE;
reg [5:0] row;
reg [8:0] index;
reg [8:0] care, target;
reg [21:0] outputs, word;
wire [21:0] combined = word | (((index & care) == target) ? outputs : 22'd0);
wire end_word = is_output ? addr[0] : &addr[1:0];
assign busy = state != IDLE || (receiving && !download);
assign write_byte = state == EMIT;
assign last = write_byte && end_word && index == ((is_micro || is_output) ? 9'd63 : 9'd511);
assign value = word[7:0];

always @(posedge clk) begin
    {care, target, outputs} <= terms[row];
    case (state)
        IDLE: if (receiving && !download && count != 0) begin
            addr <= is_micro ? 16'h5800 : is_output ? 16'h5900 : 16'h5000;
            index <= 0;
            row <= 0;
            word <= 0;
            state <= FETCH;
        end
        FETCH: state <= MATCH;
        MATCH: begin
            if (row == count[5:0] - 1'd1) begin
                word <= combined ^ (is_micro ? 22'h43fc3 : 22'd0);
                state <= EMIT;
            end else begin
                word <= combined;
                row <= row + 1'd1;
                state <= FETCH;
            end
        end
        EMIT: begin
            addr <= addr + 1'd1;
            if (end_word) begin
                index <= index + 1'd1;
                row <= 0;
                word <= 0;
                state <= last ? IDLE : FETCH;
            end else word <= word >> 8;
        end
    endcase
end

endmodule
