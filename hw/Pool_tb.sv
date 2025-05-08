`timescale 1ns/1ps

module testbench;

parameter WORD = 12;
parameter HOR = 26;
parameter ADDR_W = $clog2(HOR);

logic clock;
logic reset;
logic data_valid_in;
logic [WORD-1:0] data_in;
logic [ADDR_W-1:0] hcount_in;

logic signed [11:0] pooled_out;
logic [WORD-1:0] mem0_out [0:HOR-1];
logic [WORD-1:0] mem1_out [0:HOR-1];
logic [WORD-1:0] mem2_out [0:HOR-1];
logic [WORD-1:0] mem3_out [0:HOR-1];
logic [WORD-1:0] top_line_out [0:1];
logic [WORD-1:0] mid_line_out [0:1];

pooling dut(
    .clock(clock),
    .reset(reset),
    .data_valid_in(data_valid_in),
    .data_in(data_in),
    .hcount_in(hcount_in),

    .pooled_out(pooled_out),
    .mem0_out(mem0_out),
    .mem1_out(mem1_out),
    .mem2_out(mem2_out),
    .mem3_out(mem3_out),
    .top_line_out(top_line_out),
    .mid_line_out(mid_line_out)
);

always begin
    #500;
    clock = ~clock;
end

logic [60:0] counter;
always_ff @(negedge clock) begin
    if(reset) begin
        counter <= 0;
    end
    else begin
        counter <= counter + 1;
    end
end

initial begin
    clock = 0;
    reset = 0;
    data_in = 0;
    data_valid_in = 0;
    hcount_in = 0;

    @(negedge clock);

    @(negedge clock);
    reset =1;
    @(negedge clock);
    reset =0;
    @(negedge clock);
    @(negedge clock);
    data_valid_in = 1;
    for (integer i=0; i<26; i++) begin
        hcount_in = i;
        data_in = i;
        @(negedge clock);
    end
    $display("CLOCK CYCLE: %0d", counter);
    $display("MEM 0");
    for (integer i=0; i<26; i++) begin
        $display("row:%0d =%0d", i, mem0_out[i]);
    end
    for (integer i=0; i<26; i++) begin
        hcount_in = i;
        data_in = i;
        @(negedge clock);
    end
    $display("CLOCK CYCLE: %0d", counter);
    $display("MEM 1");
    for (integer i=0; i<26; i++) begin
        $display("row:%0d =%0d", i, mem1_out[i]);
    end
    for (integer i=0; i<26; i++) begin
        hcount_in = i;
        data_in = i;
        @(negedge clock);
    end
    $display("CLOCK CYCLE: %0d", counter);
    $display("MEM 2");
    for (integer i=0; i<26; i++) begin
        $display("row:%0d =%0d", i, mem2_out[i]);
    end
    for (integer i=0; i<26; i++) begin
        $display("CLOCK CYCLE: %0d", counter);
        $display("TOP_LINE: %0d, %0d",top_line_out[0],top_line_out[1]);
        $display("MID_LINE: %0d, %0d",mid_line_out[0],mid_line_out[1]);
        $display("POOLING RESULTS: %0d", pooled_out);
        hcount_in = i;
        data_in = 0;
        @(negedge clock);
    end
    $display("CLOCK CYCLE: %0d", counter);
    $display("MEM 3");
    for (integer i=0; i<26; i++) begin
        $display("row:%0d =%0d", i, mem3_out[i]);
    end
    for (integer i=0; i<26; i++) begin
        $display("CLOCK CYCLE: %0d", counter);
        $display("TOP_LINE: %0d, %0d",top_line_out[0],top_line_out[1]);
        $display("MID_LINE: %0d, %0d",mid_line_out[0],mid_line_out[1]);
        $display("POOLING RESULTS: %0d", pooled_out);
        hcount_in = i;
        @(negedge clock);
    end
    $display("CLOCK CYCLE: %0d", counter);
    $display("MEM 0");
    for (integer i=0; i<26; i++) begin
        $display("row:%0d =%0d", i, mem0_out[i]);
    end

    for (integer i=0; i<60; i++) begin
        $display("CLOCK CYCLE: %0d", counter);
        $display("TOP_LINE: %0d, %0d",top_line_out[0],top_line_out[1]);
        $display("MID_LINE: %0d, %0d",mid_line_out[0],mid_line_out[1]);
        $display("POOLING RESULTS: %0d", pooled_out);
        hcount_in = i %26;
        @(negedge clock);
    end
    $display("CLOCK CYCLE: %0d", counter);
    $display("MEM 1");
    for (integer i=0; i<26; i++) begin
        $display("row:%0d =%0d", i, mem1_out[i]);
    end
    

    $finish;

end


endmodule