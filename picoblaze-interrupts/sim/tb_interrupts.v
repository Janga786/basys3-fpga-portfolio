`timescale 1ns / 1ps
// Runs prog.psm on the real PicoBlaze core (kcpsm6.v) and checks that each
// rising edge on JA[0] is counted once, that LED 0 toggles with it, and that
// the count wraps from F to 0. Needs Xilinx's simulation models (see README).
module tb_interrupts;
    reg clk = 0;
    reg [7:0] JA = 0;
    wire [15:0] led;
    wire [6:0] seg;
    wire [3:0] an;
    integer i, errors = 0;

    top_pulse_counter dut(.clk(clk), .JA(JA), .led(led), .seg(seg), .an(an));

    always #5 clk = ~clk;

    initial begin
        #5000;                                  // reset and start-up code
        for (i = 1; i <= 20; i = i + 1) begin
            JA[0] = 1; #2003;                   // not aligned to the clock
            JA[0] = 0; #2003;
            if (dut.seg_out_reg !== (i & 8'h0F) || led[0] !== i[0]) errors = errors + 1;
            $display("edge %0d: count=%h led0=%b", i, dut.seg_out_reg, led[0]);
        end
        if (errors == 0) $display("PASS"); else $display("FAIL: %0d errors", errors);
        $finish;
    end
endmodule
