module control
#(
    parameter WORD = 1,
    parameter HOR = 28,

    parameter ADDR_W = $clog2(HOR),
    parameter Q = 3     // number of fractional bits
)(
//--------------Software interface  ---------------
    input logic clock,
    input logic reset,
    input logic start,
    
    //----------- image data ----------------------
    input logic image_load_done,
    input logic image_data,

    output logic pool_valid_out,
    output logic signed [7:0] pooled_out,

    input logic signed [7:0] dense_in,
    input logic dense_start,

    output logic signed [2045:0] dense_data,
    output logic dense_valid,

//--------- image memory interface (read-only) -----
    //output logic image_write_en_out,
    //output logic [11:0] img_wr_addr_out,
    //output logic img_data_out,

    //output logic [9:0] rd_img_addr,
    output logic img_en_dbg,
    //input logic rd_img_data,
//--------- weight memory interface (read only)  -----
    output logic [6:0] rd_wgt_addr,
    output logic wgt_en_dbg,
    input logic signed [7:0] rd_wgt_data,
//------------ dense weights memory interface (read only) ---
    input logic signed [7:0] dense_weight,
    output logic [14:0] dense_wgt_addr,
    output logic dense_wgt_en,

    // ------------ conv ->  Pool handshake debug
    output logic conv_valid_out, // valid signal to pool layer
    output logic signed [7:0] mac_out, // convolution output to the pool layer
    // conv layer debug
    output logic [WORD-1:0] mem0_out [0:HOR-1],
    output logic [WORD-1:0] mem1_out [0:HOR-1],
    output logic [WORD-1:0] mem2_out [0:HOR-1],
    output logic [WORD-1:0] mem3_out [0:HOR-1],
    output logic [WORD-1:0] top_line_out [0:2],
    output logic [WORD-1:0] mid_line_out [0:2],
    output logic [WORD-1:0] bot_line_out [0:2],
    // pool layer debug
    output logic signed [7:0] top_line_pool [0:1],
    output logic signed [7:0] mid_line_pool [0:1],
    output logic [16:0] counter_dbg,
    output logic [4:0] hcount_in_dbg,
    output logic [4:0] hcount,
    output logic [4:0] pool_h_count_out    
);

// ----------------- Internal signal ---------------------
logic [6:0] wgt_offset;
logic rd_img_en; // enable signal to convolution module
logic rd_wgt_en; // enable signal to convolution module
logic [4:0] hcount_in;
logic [16:0] counter;
logic count_trig;
logic conv_valid;
logic dense_en;


typedef enum logic [2:0] { S_IDLE, S_LOAD, S_COMPUTE, S_OFFSET, S_PAUSE, S_DENSE} state_t;
state_t current_state, next_state;

assign conv_valid_out = conv_valid;
assign img_en_dbg = rd_img_en;
assign wgt_en_dbg = rd_wgt_en;
assign counter_dbg =counter;
assign hcount_in_dbg = hcount_in;
assign dense_wgt_en = dense_en;

// ----------------- Write logic for image data from software into hardware --------
logic image_write_en;
logic [9:0] im_wr_addr;
logic image_write_en_out;
logic [9:0] img_wr_addr_out;
logic img_data_out;

logic [9:0] rd_img_addr;
logic rd_img_data;

assign image_write_en_out = image_write_en;
assign img_wr_addr_out = im_wr_addr;
assign img_data_out = image_data;

always_ff @(posedge clock) begin
    if(reset) begin
        im_wr_addr <= 0;
    end
    else if (image_write_en && ~image_load_done) begin
        im_wr_addr <=  im_wr_addr +1;
    end
end

//----------------------------- Pooling layer h_count ------------------------------
logic [4:0] pool_h_count;
always_ff @(posedge clock) begin
    if (reset) begin
        pool_h_count <= 0;
    end
    else if (conv_valid) begin
        pool_h_count <= (pool_h_count + 1) % 26;
    end
end

assign pool_h_count_out = pool_h_count;

//-------------------------- Pool valid output-------------------- 

logic pool_valid;
assign pool_valid_out = pool_valid;
logic signed [15:0] delta;
logic in_all ;
logic [4:0] phase; 
logic [5:0] row_offset;
logic [3:0] row_index;

///--------------- Start trigger for FSM ot move out of IDLE state -----------------------
always_ff @(posedge clock) begin
    if (reset) begin
        count_trig <= 0;
    end
    else begin
        if (image_load_done) begin
            count_trig <= 1;
        end
    end
end

always_ff @( posedge clock ) begin 
    if (reset || (next_state == S_OFFSET)) begin
        counter <= 0;
    end
    else if (count_trig) begin
        counter <= counter+1;
    end
end

//--------------------- Weight memory offset ------------------------------
always_ff @(posedge clock) begin
    if(reset) begin
        wgt_offset <= 0;
    end
    else if (current_state == S_OFFSET) begin
        wgt_offset <= wgt_offset + 9;
    end
end

///--------------- Dense Weight logic ---------------------------------------
always_ff @(posedge clock) begin
    if(reset) begin
        dense_wgt_addr <= '0;
    end
    else if (next_state == S_DENSE || current_state == S_DENSE) begin
        dense_wgt_addr <= dense_wgt_addr + 1;
    end
end

/// ---------------------------- Control FSM -------------------------------------

always_comb begin
    case (current_state)
        S_IDLE: begin // Dormant idle state, Waiting for state signal
            if(start) begin
                next_state = S_LOAD;
            end
        end

        S_LOAD: begin
            image_write_en = 1;
            if(image_load_done) begin
                next_state = S_COMPUTE;
            end
        end

        S_COMPUTE: begin 
            image_write_en = 0;
            rd_img_en = ((0 < counter) && (counter < 785)) ? 1 : 0;
            rd_img_addr = (counter < 784) ? counter : 0;
            rd_wgt_en = ((0 < counter) && (counter < 10)) ? 1 : 0;
            rd_wgt_addr = (counter < 9) ? counter + wgt_offset : 0; 
            hcount_in = (counter-1) % 28;
            // logic for convolution valid signal
                delta = counter - 94;
                in_all = (counter >= 94) && (counter < 822);
                phase = delta % 28;
            conv_valid = in_all && (phase < 26);
            // logic for pooling valid signal
                row_offset = (counter >= 183) ? ((counter - 183) % 56): '0;
                row_index  = (counter >= 183) ? ((counter - 183) / 56): '0;
            pool_valid = (counter >= 183) ? ( (row_index < 13)&& (row_offset < 26) && ((row_offset % 2) == 0)): 1'b0;

            next_state = (counter == 879) ? S_OFFSET : S_COMPUTE;
                
        end

        S_OFFSET : begin
            pool_valid = 0;
            next_state = (wgt_offset == 99) ? S_PAUSE : S_COMPUTE;
        end

        S_PAUSE : begin
            if(dense_start) begin
                next_state = S_DENSE;
            end
        end

        S_DENSE : begin
            dense_en = 1;
        end

        default: begin next_state= S_IDLE;
        dense_en = 0;
        image_write_en = 0;
        rd_img_en = 0;
        rd_img_addr = 0;
        rd_wgt_en = 0;
        rd_wgt_addr = 0;
        hcount_in = 0;
        pool_valid= 0;
        conv_valid =0;
        end
    endcase
end



//--------------------- FSM update state logic --------------------------------
always_ff @(posedge clock) begin
    current_state <=  next_state;
end

// ------------------ Convolution Layer instatiation logic -----------------------------
convolver conv(
    // -------------------- INPUTS -------------------------------------------------------
    .clock(clock),
    .reset(reset),
    .data_valid_in(rd_img_en),
    .pixel_data_in(rd_img_data),
    .hcount_in(hcount_in),
    .weight_en(rd_wgt_en),
    .weight_in(rd_wgt_data),
    .mac_out(mac_out),

    // ------------------- OUTPUTS --------------------------------------------------------
    .mem0_out(mem0_out),
    .mem1_out(mem1_out),
    .mem2_out(mem2_out),
    .mem3_out(mem3_out),
    .top_line_out(top_line_out),
    .mid_line_out(mid_line_out),
    .bot_line_out(bot_line_out),
    .hcount(hcount)
);

// ------------------------- Pooling Layer  instation logic ----------------------------------
pooling pool(
    // ----------- INPUTS --------------------------------------------------------------------
    .clock(clock),
    .reset(reset),
    .data_valid_in(conv_valid),
    .data_in(mac_out),
    .hcount_in(pool_h_count),

    // ----------  OUTPUTS --------------------------------------------------------------------
    .pooled_out(pooled_out),
    .top_line_out(top_line_pool),
    .mid_line_out(mid_line_pool)  
);

// ------------------------ Dense Layer instantiation logic ----------------------

dense dense1(
    // ------------ INPUTS -------------------------------------------------------
    .clock(clock),
    .reset(reset),
    .data_in(dense_in),
    .weight(dense_weight),
    .enable(dense_en),

    // -------------- OUTPUTS -----------------------------------------------------
    .output_data(dense_data),
    .dense_valid(dense_valid),
    .count_dbg()
);

// ----------------------- Image Mem instantiation logic ----------------------------
image_mem image(
    .clk(clock),
    .we_b(image_write_en_out),
    .data_in_b(img_data_out),
    .addr_b(img_wr_addr_out),

    .addr_a(rd_img_addr),
    .data_out_a(rd_img_data)
);


endmodule