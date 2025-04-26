// Parameterized Dual-Port Synchronous RAM for Data Memory

module data_mem #(
    
    // Parameters
    // DATA_WIDTH: width (in bits) of each memory location (intermediate data)
    parameter DATA_WIDTH = 8,
    // MEM_DEPTH: number of memory locations (size needed for largest intermediate layer result)
    parameter MEM_DEPTH  = 5408,
    // ADDR_WIDTH: width (in bits) of the address bus for each port, addresses (MEM_DEPTH) locations
    parameter ADDR_WIDTH = 13
) (
    // Common Ports
    // clk: clock input signal
    input logic                  clk,

    // Port A Interface
    // we_a: write enable signal for Port A (1 = write, 0 = read)
    input logic                  we_a,
    // addr_a: address input bus for Port A
    input logic [ADDR_WIDTH-1:0] addr_a,
    // data_in_a: data input bus for Port A
    input logic [DATA_WIDTH-1:0] data_in_a,
    // data_out_a: data output bus for Port A
    output logic [DATA_WIDTH-1:0] data_out_a,

    // Port B Interface
    // we_b: write enable signal for Port B (1 = write, 0 = read)
    input logic                  we_b,
    // addr_b: address input bus for Port B
    input logic [ADDR_WIDTH-1:0] addr_b,
    // data_in_b: data input bus for Port B
    input logic [DATA_WIDTH-1:0] data_in_b,
    // data_out_b: data output bus for Port B
    output logic [DATA_WIDTH-1:0] data_out_b
);

    // mem_array: shared array for ports A and B, with 'MEM_DEPTH' locations, each 'DATA_WIDTH' bits wide
    
    logic [DATA_WIDTH-1:0] mem_array [MEM_DEPTH-1:0];

    always_ff @(posedge clk) begin

        // (how does one port get priority if both we are high, make sure both wes are never asserted high)????


        // Port A Write Operation
        if (we_a) begin
            // if Port A write enable is high, write data_in_a to the location specified by addr_a
            mem_array[addr_a] <= data_in_a;
        end

        // Port A Read Operation
        data_out_a <= mem_array[addr_a];

        // Port B Write Operation
        if (we_b) begin
            mem_array[addr_b] <= data_in_b;
        end

        // Port B Read Operation
        data_out_b <= mem_array[addr_b];

    end

endmodule