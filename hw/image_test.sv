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

logic d_we_b;
logic [7:0] denseram_data_in;
logic [14:0] d_addr;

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
logic img_en_dbg;
logic wgt_en_dbg;

logic signed [7:0] pooled_out;
logic pool_valid_out;
logic signed [7:0] top_line_pool [0:1];
logic signed [7:0] mid_line_pool [0:1];
logic [4:0] pool_h_count_out;

logic signed [7:0] dense_weight;
logic [14:0] dense_wgt_addr;
logic dense_wgt_en;
logic signed [7:0] dense_in;
logic dense_start;
logic signed [2045:0] dense_data;
logic dense_valid;

control dut(
    .clock(clock),
    .reset(reset),
    .start(start),
    .image_data(image_data),
    .image_load_done(image_load_done),

  //.rd_img_addr(rd_img_addr),
  //.rd_img_data(rd_img_data),
    .rd_wgt_addr(rd_wgt_addr),
    .rd_wgt_data(rd_wgt_data),
    .conv_valid_out(conv_valid_out),
    .mac_out(mac_out),

   // .image_write_en_out(image_write_en_out),
   //.img_wr_addr_out(img_wr_addr_out),
   //.img_data_out(img_data_out),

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
    .pool_h_count_out(pool_h_count_out),
    
    .dense_weight(dense_weight),
    .dense_wgt_addr(dense_wgt_addr),
    .dense_wgt_en(dense_wgt_en),
    .dense_in(dense_in),
    .dense_start(dense_start),
    .dense_data(dense_data),
    .dense_valid(dense_valid)
);

weight_mem weights(
    .clk(clock),
    .we_b(w_we_b),
    .data_in_b (w_data_in_b),
    .addr_b (w_addr_b),

    .addr_a(rd_wgt_addr),
    .data_out_a(rd_wgt_data)
);

/*image_mem image(
    .clk(clock),
    .we_b(image_write_en_out),
    .data_in_b(img_data_out),
    .addr_b(img_wr_addr_out),

    .addr_a(rd_img_addr),
    .data_out_a(rd_img_data)
);*/

dense_mem dense(
  .clk(clock),
  .addr_a(dense_wgt_addr),
  .data_out_a(dense_weight),

  .we_b(d_we_b),
  .data_in_b(denseram_data_in),
  .addr_b(d_addr)
  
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
logic [7:0] tb_weights [0:107];
logic tb_image [0:783];
logic [16:0] counter;

initial begin
    clock = 0;
    reset = 0;
    start = 0;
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


    fd = $fopen("weights.mem", "r");
    if (fd == 0) begin
      $error("ERROR: could not open weights.mem - simulation will stop");
      $finish;
    end else begin
      $fclose(fd);               // close the temporary handle
      $readmemh("weights.mem", tb_weights);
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

    for (integer i =0; i< 108; i++) begin
            w_we_b = 1;
            w_addr_b = i;
            w_data_in_b = tb_weights[i];  
            @(negedge clock);    
    end
    w_we_b =0;
    w_addr_b = 0;

  for (int val = 1; val <= 12; val++) begin
    for (int i = 0; i < 2028; i++) begin
      d_we_b            = 1;
      d_addr            = (val-1)*2028 + i;
      denseram_data_in  = val;
      @(negedge clock);

    end
  end
  d_we_b = 0;
    

    @(negedge clock);
    @(negedge clock);
    reset =1;
    @(negedge clock);
    reset =0;
    @(negedge clock);
    @(negedge clock);
    start = 1;
    counter = 0;
    @(negedge clock);
    for (integer i =0; i< 784; i++) begin
            image_data = tb_image[i];  
            @(negedge clock);    
    end
    image_load_done = 1;
    @(negedge clock);
    for (int i = 0; i < 10570; i++) begin
      /*  $fdisplay(logfile,"This is cycle %0d since start", counter_dbg);
        $fdisplay(logfile,"Data from Image memory to convolution module: %0d", rd_img_data);
        $fdisplay(logfile, "Image enable load signal to convolution module: %0d", img_en_dbg);
        $fdisplay(logfile, "Weight enable load signal to convolution module: %0d", wgt_en_dbg);
        $fdisplay(logfile,"Data from Weight memory to convolution module: %0d", rd_wgt_data);
        $fdisplay(logfile,"This is hcount_in: %0d", hcount_in_dbg);
        $fdisplay(logfile,"TOP_LINE: %0d, %0d, %0d",top_line_out[0],top_line_out[1], top_line_out[2]);
        $fdisplay(logfile,"MID_LINE: %0d, %0d, %0d",mid_line_out[0],mid_line_out[1], mid_line_out[2]);
        $fdisplay(logfile,"BOT_LINE: %0d, %0d, %0d",bot_line_out[0],bot_line_out[1], bot_line_out[2]);
        $fdisplay(logfile,"This is the convolver output: %0d", mac_out);
        $fdisplay(logfile,"Convolver validity output: %0d", conv_valid_out);
        $fdisplay(logfile, "------------------------------------------------------------------------");
        $fdisplay(logfile, "Pool_h_count: %0d", pool_h_count_out);
        $fdisplay(logfile,"TOP_LINE: %0d, %0d",top_line_pool[0],top_line_pool[1]);
        $fdisplay(logfile,"MID_LINE: %0d, %0d",mid_line_pool[0],mid_line_pool[1]);
        $fdisplay(logfile, "MAX POOL OUTPUT: %0d, MAX POOL VALID: %0d", pooled_out, pool_valid_out);
        $fdisplay(logfile, "");*/

      if (conv_valid_out) begin
       //fdisplay(conv,"Cycle: %0d", counter_dbg);
        $fdisplay(conv, "%0d", mac_out);
      end

      if (pool_valid_out) begin
       //fdisplay(pool,"Cycle: %0d", counter_dbg);
        $fdisplay(pool, "%0d", pooled_out);

      end

      /*$display("This is cycle %0d since start", counter_dbg);
        $display("Data from Image memory to convolution module: %0d", rd_img_data);
        $display( "Image enable load signal to convolution module: %0d", img_en_dbg);
        $display( "Weight enable load signal to convolution module: %0d", wgt_en_dbg);
        $display("Data from Weight memory to convolution module: %0d", rd_wgt_data);
        $display("This is hcount_in: %0d", hcount_in_dbg);
        $display("TOP_LINE: %0d, %0d, %0d",top_line_out[0],top_line_out[1], top_line_out[2]);
        $display("MID_LINE: %0d, %0d, %0d",mid_line_out[0],mid_line_out[1], mid_line_out[2]);
        $display("BOT_LINE: %0d, %0d, %0d",bot_line_out[0],bot_line_out[1], bot_line_out[2]);
        $display("This is the convolver output: %0d", mac_out);
        $display("Convolver validity output: %0d", conv_valid_out);
        $display( "------------------------------------------------------------------------");
        $display ("MAX POOL OUTPUT: %0d, MAX POOL VALID: %0d", pooled_out, pool_valid_out);
        counter = counter+1;*/
       /* if( wgt_en_dbg) begin
        $display("This is cycle %0d since start", counter_dbg);
        $display (" Weight address: %0d", rd_wgt_addr);
        end*/
        @(negedge clock);
    end
   // $display("--------------------------------------");
    //$display("Before dense start signal is triggered");
    //$display("Dense Weight Address: %0d", dense_wgt_addr);
   // $display("Dense Weight read: %0d", dense_wgt_en);
   // $display("Data from dense weight RAM: %0d", dense_weight);
    //   $display(" Dense valid: %0d", dense_valid);
   //   $display(" Output of dense layer mult signal: %0d", dense_data);
    dense_start = 1;
    @(negedge clock);
    for(int i = 0; i < 20400; i++) begin
      dense_in =1;
     // $display("-------------------------------------");
     // $display("After dense start is triggered");
     // $display("Dense pixel: %0d", dense_in);
     // $display("Dense Weight Address: %0d", dense_wgt_addr);
     // $display("Dense Weight read: %0d", dense_wgt_en);
     // $display("Data from dense weight RAM: %0d", dense_weight);
     // $display("-------------------------------------");
      $display(" Dense valid: %0d", dense_valid);
      $display(" Output of dense layer mult signal: %0d", dense_data);

      @(negedge clock);
    end

    $finish;

end

endmodule