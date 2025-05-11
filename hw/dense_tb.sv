`timescale 1ns/1ps

module testbench;
logic clock;
logic reset;
logic signed [7:0] data_in;
logic signed [7:0] weight;
logic signed [2045:0] output_data;
logic dense_valid;
logic enable;
logic  [10:0] count_dbg;

dense dut (
    .clock(clock),
    .reset(reset),
    .data_in(data_in),
    .weight(weight),
    .output_data(output_data),
    .dense_valid(dense_valid),
    .enable(enable),
    .count_dbg(count_dbg)
);

always begin
    #5000;
    clock = ~clock;
end

initial begin
    clock = 0;
    reset = 0;
    enable = 0;
    data_in = 0;
    weight = 0;
    @(negedge clock);
    @(negedge clock);
    reset =1;
    @(negedge clock);
    reset =0;
    @(negedge clock);
    @(negedge clock);
    enable = 1;
    @(negedge clock);
    for (int i = 0; i < 2040; i= i+1) begin
        if (i < 2028) begin
            data_in = 1;
            weight = 1;
        end
        if (dense_valid) begin
            $display ("Clock cycle: %0d ", count_dbg);
            $display (" Output: %0d", output_data);
        end
            @(negedge clock);
    end


    $finish;
end

endmodule