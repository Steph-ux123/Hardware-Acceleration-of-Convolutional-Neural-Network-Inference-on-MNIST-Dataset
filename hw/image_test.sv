`timescale 1ns/1ps

module testbench;
parameter WORD = 1;
parameter HOR = 28;

parameter ADDR_W = $clog2(HOR);
parameter Q = 3 ;  

logic clock;
logic reset;

logic image_load_done;
logic image_data;
logic image_write_en;
logic [9:0] img_wr_addr;

logic [3:0] dense_address;
logic signed [31:0] dense_output;
logic dense_done;


// ------------ conv ->  Pool handshake
logic conv_valid_out; // valid signal to pool layer
logic signed [31:0] mac_out; // convolution output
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
    .image_data(image_data),
    .image_load_done(image_load_done),
    .image_write_en(image_write_en),
    .img_wr_addr(img_wr_addr),

    .dense_address(dense_address),
    .dense_output(dense_output),
    .dense_done(dense_done),

 
    .conv_valid_out(conv_valid_out),
    .mac_out(mac_out),

   

    //.mem0_out(mem0_out),
    //.mem1_out(mem1_out),
    //.mem2_out(mem2_out),
    //.mem3_out(mem3_out),
    //.top_line_out(top_line_out),
    //.mid_line_out(mid_line_out),
    //.bot_line_out(bot_line_out),
    .counter_dbg(counter_dbg),
    //.hcount_in_dbg(hcount_in_dbg),
    //.hcount(hcount),
    //.img_en_dbg(img_en_dbg),
    .pooled_out(pooled_out),
    .pool_valid_out(pool_valid_out)
    //.top_line_pool(top_line_pool),
   // .mid_line_pool(mid_line_pool),
    //.pool_h_count_out(pool_h_count_out),
    
    //.dense_weight(dense_weight),
   // .dense_wgt_addr(dense_wgt_addr),
);

// ------------------------------ clock ------------------------------
always begin
    #5000;
    clock = ~clock;
end
// --------------------------- internal signals ------------------------
integer logfile;
integer fd;
integer pool;
integer conv;
logic [16:0] counter;
logic tb_image[0:783];

initial begin
    clock = 0;
    reset = 0;
    image_load_done = 0;

     logfile = $fopen("debug.txt", "w");
    if (logfile == 0) begin
      $error("ERROR: could not open debug.txt");
      $finish;
    end

    pool = $fopen("pool_output.txt", "w");
    if (pool == 0) begin
      $error("ERROR: could not open pool_output.txt");
      $finish;
    end

    conv = $fopen("conv_output.txt", "w");
    if (conv == 0) begin
      $error("ERROR: could not open conv_output.txt");
      $finish;
    end


    fd = $fopen("image.mem", "r");
    if (fd == 0) begin
      $error("ERROR: could not open image.mem - simulation will stop");
      $finish;
    end else begin
      $fclose(fd);               // close the temporary handle
      $readmemb("image.mem", tb_image);
    end   

    @(negedge clock);
    @(negedge clock);
    reset =1;
    @(negedge clock);
    reset =0;
    @(negedge clock);
    @(negedge clock);
    counter = 0;
    @(negedge clock);
    for (integer i =0; i< 784; i++) begin
            image_write_en = 1;
            image_data = tb_image[i];  
            img_wr_addr = i;
            @(negedge clock);    
    end
    image_write_en =0;
    image_load_done = 1;
    @(negedge clock);
    for (int i = 0; i < 30900; i++) begin

      if (conv_valid_out) begin
       //fdisplay(conv,"Cycle: %0d", counter_dbg);
        $fdisplay(conv, "%0d", mac_out);
      end

      if (pool_valid_out) begin
       //fdisplay(pool,"Cycle: %0d", counter_dbg);
        $fdisplay(pool, "%0d", pooled_out);

      end
     /* if (dense_done) begin
        $display("Dense done: %0d", dense_done);
      end*/
      @(negedge clock);
    end
    @(negedge clock);
   for (int i = 0; i < 11; i++) begin
      if (i < 10) begin
        dense_address = i;
      end
      $fdisplay(logfile,"Dense data: %0d", dense_output);
      @(negedge clock);
    end
    
    $finish;

end

endmodule