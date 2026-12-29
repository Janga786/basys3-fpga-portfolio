// Three basic flip-flops that kcpsm6.v uses and Xilinx's open simulation
// library leaves out. For simulation only.
`timescale 1ps / 1ps
module FD  #(parameter INIT = 1'b0)(output reg Q, input C, input D);
    initial Q = INIT;
    always @(posedge C) Q <= #100 D;
endmodule
module FDR #(parameter INIT = 1'b0)(output reg Q, input C, input D, input R);
    initial Q = INIT;
    always @(posedge C) Q <= #100 R ? 1'b0 : D;
endmodule
module FDS #(parameter INIT = 1'b1)(output reg Q, input C, input D, input S);
    initial Q = INIT;
    always @(posedge C) Q <= #100 S ? 1'b1 : D;
endmodule
