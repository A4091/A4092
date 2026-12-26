`timescale 1ns/1ps
// U6 uses one DIR on A4092 and separate /CE inputs on A4770.
// Check the RTL output enables for both possible grant orders. The
// delayed BMASTER below illustrates skew, not fitted device timing.
module tb_u6_contention;
`include "check.vh"
    reg master_n=1, mybus=0;
    wire bmaster, aboel_n;

    buffercontrol dut(.MASTER_n(master_n), .mybus(mybus),
        .dma_aboel(mybus), .dma_aboeh(1'b0), .Z_FCS_n(1'b1),
        .slave(1'b0), .READ(1'b1), .DOE(1'b0), .DTACK_n(1'b1),
        .DS_n(4'hf), .BMASTER(bmaster), .ABOEL_n(aboel_n));

    // With /OE active the '543 can enable both directions if the
    // direct /MASTER input changes ahead of the CPLD's BMASTER.
    wire #7 delayed_bmaster = bmaster;
    wire overlap = !aboel_n && !master_n && !delayed_bmaster;
    time start_time;
    always @(posedge overlap) start_time = $time;
    always @(negedge overlap)
        if ($time > 7)
            $display("  U6 model with 7 ns skew: overlap %0d ns", $time-start_time);

    initial begin
        #20;
        chk(!aboel_n && !bmaster, "slave direction enabled");
        mybus=1;
        #20;
        chk(aboel_n, "Zorro grant first shuts off U6 until NCR owns bus");
        master_n=0;
        #20;
        chk(!aboel_n && bmaster && !overlap, "master direction enabled");
        mybus=0;
        #20;
        chk(aboel_n, "grant withdrawal isolates the local master");
        master_n=1;
        #20;
        chk(!aboel_n && !bmaster, "slave direction restored");
        master_n=0;
        #20;
        chk(aboel_n && !overlap, "local grant alone keeps U6 off");
        mybus=1;
        #20;
        chk(!aboel_n && bmaster && !overlap, "late Zorro grant enables master");
        summary("tb_u6_contention");
        $finish;
    end
endmodule
