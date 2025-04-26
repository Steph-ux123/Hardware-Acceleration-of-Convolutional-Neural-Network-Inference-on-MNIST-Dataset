// Parameterized Single-Port Synchronous RAM for Combined Weight and Bias Memory

module weight_mem #(

    // Parameters
    // DATA_WIDTH: width (in bits) of each memory location (for weights and biases)
    parameter DATA_WIDTH = 8,
    // MEM_DEPTH: number of memory locations (total weights + total biases)
    parameter MEM_DEPTH  = 34826, // # of total (weights + biases) address locations
    // ADDR_WIDTH: width (in bits) of the address bus, large enough to address MEM_DEPTH locations
    parameter ADDR_WIDTH = 16
) (
    // Ports
    // clk: clock input signal
    input logic                  clk,
    // we: write enable signal (1 = write, 0 = read)
    input logic                  we,
    // addr: address input bus to select specific weight or bias
    input logic [ADDR_WIDTH-1:0] addr,
    // data_in: data input bus for loading weights or biases
    input logic [DATA_WIDTH-1:0] data_in,
    // data_out: data output bus for reading weights or biases during computation
    output logic [DATA_WIDTH-1:0] data_out
);

    // mem_array: memory array to store weight and biases with 'MEM_DEPTH' locations, each 'DATA_WIDTH' bits wide
    // [0: 34719] - storage for weights
    // [34720: 34825] - storage for biases (Placeholder addresses)
    logic [DATA_WIDTH-1:0] mem_array [MEM_DEPTH-1:0];

    always_ff @(posedge clk) begin

        // Write Operation (Loading Weights/Biases)
        if (we) begin
            // if write enable is high, load the input data (data_in) into the memory location specified by 'addr'
            // loads weights and bias values into their respective address ranges
            mem_array[addr] <= data_in;
        end

        // Read Operation (Fetching Weights/Biases for Computation)
        // output data (data_out) is assigned the value from the weight or bias mem location as needed by the computation block
        // reads the old value before the write completes when writing to the same address
        data_out <= mem_array[addr];
    end

endmodule