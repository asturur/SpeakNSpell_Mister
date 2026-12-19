// Feed the MiSTer file transfers to the same loader used in SpeakNSpell.sv.
module loader_driver (
    input         clk,
    output        download, wr,
    output  [2:0] machine,
    output [26:0] addr,
    output  [7:0] data
);
reg active = 0, strobe = 0;
reg [15:0] idx = 0;
reg [26:0] offset = 0;
reg [7:0] byte_in = 0;
wire busy, panel, cart;

mame_loader loader(
    .clk            ( clk      ),
    .ioctl_download ( active   ),
    .ioctl_wr       ( strobe   ),
    .ioctl_index    ( idx      ),
    .ioctl_addr     ( offset   ),
    .ioctl_dout     ( byte_in  ),
    .ioctl_wait     ( busy     ),
    .panel_download ( panel    ),
    .cart_download  ( cart     ),
    .download       ( download ),
    .machine        ( machine  ),
    .wr             ( wr       ),
    .addr           ( addr     ),
    .data           ( data     )
);

reg [7:0] buffer [0:71879];
task send_files(input string prefix);
    integer part, fd, n, i;
    reg [7:0] slot;
    begin
        fd = $fopen({prefix,"slot"}, "r");
        if (fd == 0 || $fscanf(fd, "%d", slot) != 1) $fatal(1, "Missing loader slot");
        $fclose(fd);
        for (part = 0; part <= 48; part = part + 1) begin
            fd = $fopen($sformatf("%spart%0d", prefix, part), "rb");
            if (fd != 0) begin
                n = $fread(buffer, fd);
                $fclose(fd);
                idx = {part[7:0], slot};
                active = 1;
                @(negedge clk);
                if (panel !== (part == 0) || cart) $fatal(1, "wrong slot %h",idx);
                for (i = 0; i < n; i = i+1) begin
                    strobe = 1;
                    offset = i[26:0];
                    byte_in = buffer[i];
                    @(negedge clk);
                end
                active = 0;
                strobe = 0;
                @(negedge clk);
                while (busy) @(negedge clk);
                repeat (2) @(negedge clk);
            end
        end
    end
endtask
endmodule
