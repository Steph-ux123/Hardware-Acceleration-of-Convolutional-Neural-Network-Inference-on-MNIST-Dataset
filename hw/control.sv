module control
#(
    parameter WORD = 1,
    parameter HOR = 28,

    parameter ADDR_W = $clog2(HOR),
    parameter Q = 3     // number of fractional bits
)(
    input logic clock,
    input logic reset,
    input logic start,
//--------- image memory interface (read-only) -----
    output logic [9:0] rd_img_addr,
    output logic img_en_dbg,
    input logic rd_img_data,
//--------- weight memory interface (read only) C1 -----
    output logic [6:0] rd_wgt_addr,
    output logic wgt_en_dbg,
    input logic signed [7:0] rd_wgt_data,
// ------------ conv ->  Pool handshake
    output logic conv_valid, // valid signal to pool layer
    output logic signed [11:0] mac_out, // convolution outputs

    output logic signed [11:0] pooled_out,

    output logic [WORD-1:0] mem0_out [0:HOR-1],
    output logic [WORD-1:0] mem1_out [0:HOR-1],
    output logic [WORD-1:0] mem2_out [0:HOR-1],
    output logic [WORD-1:0] mem3_out [0:HOR-1],
    output logic [WORD-1:0] top_line_out [0:2],
    output logic [WORD-1:0] mid_line_out [0:2],
    output logic [WORD-1:0] bot_line_out [0:2],

    output logic [16:0] counter_dbg,
    output logic [4:0] hcount_in_dbg,
    output logic [4:0] hcount
);

logic [4:0] wgt_offset;
logic rd_img_en; // enable signal to convolution module
logic rd_wgt_en; // enable signal to convolution module
logic [4:0] hcount_in;
logic [16:0] counter;
logic count_trig;

assign img_en_dbg = rd_img_en;
assign wgt_en_dbg = rd_wgt_en;

assign counter_dbg =counter;
assign hcount_in_dbg = hcount_in;
typedef enum logic [1:0] { S_IDLE, S_COMPUTE, S_READ_CONV, S_POOL} state_t;
state_t current_state, next_state;

// Code to decide valid convolutions/////////////////////////////////////
int START = 92; // first valid cycl
int STRIDE = 28; // 
int WIDTH = 26;
int ROWS = 26;

logic signed [15:0] delta;
logic in_all ;

logic [4:0] phase; 
///////////////////////////////////////////////////////////

always_comb begin
    case (current_state)
        S_IDLE: begin // Dormant idle state, Waiting for state signal
            if(start) begin
                next_state = S_COMPUTE;
            end
        end

        S_COMPUTE: begin 
            rd_img_en = ((0 < counter) && (counter < 785)) ? 1 : 0;
            rd_img_addr = (counter < 784) ? counter : 0;
            rd_wgt_en = ((0 < counter) && (counter < 10)) ? 1 : 0;
            rd_wgt_addr = (counter < 9) ? counter + wgt_offset : 0; 
            hcount_in = (counter-1) % 28;
                delta = counter - 94;
                in_all = (counter >= 94) && (counter < 822);
                phase = delta % 28;
            conv_valid = in_all && (phase < 26);
        end
        default: begin next_state= S_IDLE;
        rd_img_en = 0;
        rd_img_addr = 0;
        rd_wgt_en = 0;
        rd_wgt_addr = 0;
        hcount_in = 0;
        conv_valid =0;
        end
    endcase
end

always_ff @(posedge clock) begin
    if (reset) begin
        counter <= 0;
        count_trig <= 0;
    end
    else begin
        if (start) begin
            count_trig <= 1;
        end
        if(count_trig) begin
        counter <= counter+1;
        end
    end
end

always_ff @(posedge clock) begin
    if(reset) begin
        wgt_offset <= 0;
    end
end

always_ff @(posedge clock) begin
    current_state <=  next_state;
end

convolver conv(
    .clock(clock),
    .reset(reset),
    .data_valid_in(rd_img_en),
    .pixel_data_in(rd_img_data),
    .hcount_in(hcount_in),
    .weight_en(rd_wgt_en),
    .weight_in(rd_wgt_data),
    .mac_out(mac_out),

    .mem0_out(mem0_out),
    .mem1_out(mem1_out),
    .mem2_out(mem2_out),
    .mem3_out(mem3_out),
    .top_line_out(top_line_out),
    .mid_line_out(mid_line_out),
    .bot_line_out(bot_line_out),
    .hcount(hcount)
);

pooling pool(
    .clock(clock),
    .reset(reset),
    .data_valid_in(conv_valid),
    .data_in(mac_out),
    .hcount_in(),

    .pooled_out(pooled_out)
    
);


endmodule