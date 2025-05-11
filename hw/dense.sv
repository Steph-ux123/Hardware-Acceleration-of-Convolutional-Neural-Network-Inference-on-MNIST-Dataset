module dense(
    input logic clock,
    input logic reset,
    input logic signed [7:0] data_in,
    input logic signed [7:0] weight,
    input logic enable,

    output logic signed [2045:0] output_data,
    output logic dense_valid,
    output logic [10:0] count_dbg
);

logic [16:0] mult;
logic [2045:0] sum;

logic [10:0] count;

assign count_dbg = count;

always_ff @(posedge clock) begin
    if (reset) begin
        mult <= 0;
        sum <= 0;

    end
    else if (count == 2029) begin
        sum <= mult;
    end
    else if (enable) begin
        mult <= data_in * weight;
        sum <=  sum + mult;
    end 
    else begin
        mult <= 0;
    end
end

always_ff @(posedge clock) begin
    if (reset) begin
        count <= 0;
    end
    else if (count == 2029) begin
        count <= 2 ;
    end
    else if (enable) begin
        count <= count +1;
    end
end

assign output_data =  sum;
assign dense_valid = (count == 2029) ? 1 : 0;



endmodule