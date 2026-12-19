module loader_tb;
reg clk = 0;
always #1 clk = ~clk;
wire download, wr;
wire [2:0] machine;
wire [26:0] addr;
wire [7:0] data;
loader_driver driver(.*);

reg [7:0] memory [0:39295];
always @(posedge clk) if (wr) begin
    if (!download || addr >= 39296) $fatal(1, "stray write to %h",addr);
    memory[addr] <= data;
end

integer fd, i, size;
reg [2:0] expected;
initial begin
    repeat (5) @(negedge clk);
    driver.send_files("");
    if ($test$plusargs("switch")) begin
        if (download || machine !== 0) $fatal(1, "Expected Grillo");
        driver.send_files("incomplete/");
        if (!download) $fatal(1, "Reused chips from previous machine");
        driver.send_files("us81/");
        if (download || machine !== 6) $fatal(1, "Expected US 1981");
        driver.send_files("");
    end
    if (!$value$plusargs("machine=%d", expected)) $fatal(1, "missing machine");
    if (!$value$plusargs("size=%d", size)) $fatal(1, "missing size");
    if (download || machine !== expected) $fatal(1, "loading=%b machine=%d",download,machine);
    fd = $fopen("actual", "wb");
    for (i = 0; i < size; i = i+1) begin
        if (^memory[i] === 1'bx) $fatal(1, "missing byte %h", i);
        $fwrite(fd, "%c", memory[i]);
    end
    $fclose(fd);
    $finish;
end
initial #4000000 $fatal(1, "loader timeout");
endmodule
