// Parameterized Single-Port RAM for Image Memory

module image_mem #(

    // Parameters
    // DATA_WIDTH: width (in bits) of each memory location (pixel data)
    parameter DATA_WIDTH = 1,
    // MEM_DEPTH: # of memory locations (total pixels)
    parameter MEM_DEPTH  = 784,
    // ADDR_WIDTH: width (in bits) of the address bus (10 for MEM_DEPTH = 784)
    parameter ADDR_WIDTH = 10
) (
    // Ports
    // clk: clock input signal
    input logic                  clk,
    // we: write enable signal (1 = write, 0 = read)
    input logic                  we,
    // addr: address input bus
    input logic [ADDR_WIDTH-1:0] addr,
    // data_in: data input bus
    input logic [DATA_WIDTH-1:0] data_in,
    // data_out: data output bus
    output logic [DATA_WIDTH-1:0] data_out
);

    // mem_array: memory array that has 'MEM_DEPTH' locations, each 'DATA_WIDTH' bits wide
    logic [DATA_WIDTH-1:0] mem_array [MEM_DEPTH-1:0];

    always_ff @(posedge clk) begin

        // Write Operation
        if (we) begin
            // write the input data (data_in) into the memory location specified by 'addr'
            mem_array[addr] <= data_in;
        end

        // Read Operation
        // output data (data_out) is always assigned value of in 'addr' on the clock edge
        // reads the old value before the write completes when writing to the same address
        data_out <= mem_array[addr];
    end

endmodule
