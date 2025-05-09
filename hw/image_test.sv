`timescale 1ns/1ps

module testbench;
parameter WORD = 1;
parameter HOR = 28;

parameter ADDR_W = $clog2(HOR);
parameter Q = 3 ;  

logic clock;
logic reset;
logic start;
logic w_we_b;
logic [7:0] w_data_in_b;
logic [7:0] w_addr_b;

logic image_load_done;
logic image_data;

//--------- image memory interface (read-only) -----
logic image_write_en_out;
logic [11:0] img_wr_addr_out;
logic img_data_out;

logic [9:0] rd_img_addr;
logic rd_img_data;
//--------- weight memory interface (read only) C1 -----
logic [6:0] rd_wgt_addr;
logic signed [7:0] rd_wgt_data;
// ------------ conv ->  Pool handshake
logic conv_valid_out; // valid signal to pool layer
logic signed [7:0] mac_out; // convolution output
logic [WORD-1:0] mem0_out [0:HOR-1];
logic [WORD-1:0] mem1_out [0:HOR-1];
logic [WORD-1:0] mem2_out [0:HOR-1];
logic [WORD-1:0] mem3_out [0:HOR-1];
logic [WORD-1:0] top_line_out [0:2];
logic [WORD-1:0] mid_line_out [0:2];
logic [WORD-1:0] bot_line_out [0:2];

logic [16:0] counter_dbg;
logic [4:0] hcount_in_dbg;
logic [4:0] hcount;
integer logfile;
logic img_en_dbg;
logic wgt_en_dbg;

logic signed [7:0] pooled_out;
logic pool_valid_out;
logic signed [7:0] top_line_pool [0:1];
logic signed [7:0] mid_line_pool [0:1];
logic [4:0] pool_h_count_out;

control dut(
    .clock(clock),
    .reset(reset),
    .start(start),
    .image_data(image_data),
    .image_load_done(image_load_done),

    .rd_img_addr(rd_img_addr),
    .rd_img_data(rd_img_data),
    .rd_wgt_addr(rd_wgt_addr),
    .rd_wgt_data(rd_wgt_data),
    .conv_valid_out(conv_valid_out),
    .mac_out(mac_out),

    .image_write_en_out(image_write_en_out),
    .img_wr_addr_out(img_wr_addr_out),
    .img_data_out(img_data_out),

    .mem0_out(mem0_out),
    .mem1_out(mem1_out),
    .mem2_out(mem2_out),
    .mem3_out(mem3_out),
    .top_line_out(top_line_out),
    .mid_line_out(mid_line_out),
    .bot_line_out(bot_line_out),
    .counter_dbg(counter_dbg),
    .hcount_in_dbg(hcount_in_dbg),
    .hcount(hcount),
    .img_en_dbg(img_en_dbg),
    .wgt_en_dbg(wgt_en_dbg),
    .pooled_out(pooled_out),
    .pool_valid_out(pool_valid_out),
    .top_line_pool(top_line_pool),
    .mid_line_pool(mid_line_pool),
    .pool_h_count_out(pool_h_count_out)
);

weight_mem weights(
    .clk(clock),
    .we_b(w_we_b),
    .data_in_b (w_data_in_b),
    .addr_b (w_addr_b),

    .addr_a(rd_wgt_addr),
    .data_out_a(rd_wgt_data)
);

image_mem image(
    .clk(clock),
    .we_b(image_write_en_out),
    .data_in_b(img_data_out),
    .addr_b(img_wr_addr_out),

    .addr_a(rd_img_addr),
    .data_out_a(rd_img_data)
);

always begin
    #5000;
    clock = ~clock;
end

integer logfile;

initial begin
    clock = 0;
    reset = 0;
    start = 0;
    image_load_done = 0;

logfile = $fopen("img_load.txt", "w");
    if (logfile == 0) begin
      $error("ERROR: could not open img_load.txt");
      $finish;
    end

 @(negedge clock);
@(negedge clock);
reset =1;
@(negedge clock);
reset =0;
@(negedge clock);
@(negedge clock);
start = 1;
$fdisplay(logfile,"Data valid to IMEM: %0d", image_write_en_out);
$fdisplay(logfile,"Data addres to IMEM: %0d", img_wr_addr_out);
$fdisplay(logfile,"Data to IMEM: %0d", img_data_out );
@(negedge clock);
for (int i = 0; i < 20;  i++) begin
    image_data = 0;
    $fdisplay(logfile,"Data valid to IMEM: %0d", image_write_en_out);
    $fdisplay(logfile,"Data addres to IMEM: %0d", img_wr_addr_out);
    $fdisplay(logfile,"Data to IMEM: %0d", img_data_out );
    @(negedge clock);
end

image_load_done = 1;
@(negedge clock);
$fdisplay(logfile,"Data valid to IMEM: %0d", image_write_en_out);
$fdisplay(logfile,"Data addres to IMEM: %0d", img_wr_addr_out);
$fdisplay(logfile,"Data to IMEM: %0d", img_data_out );

$finish;

end

endmodule