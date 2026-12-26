`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    12:11:44 07/20/2025
// Design Name:
// Module Name:    interrupthandling
// Project Name:
// Target Devices:
// Tool versions:
// Description:
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
module interrupthandling(
    input clk,
    input intreg_cycle,
    input IORST_n,
    input DOE,
    input DS0_n,
    input READ,
    input set_reset,
    input [7:0] din,
    output reg [7:0] dout = 8'd24,  // Spurious interrupt Vector
    output vector_read,
    output dtack,
    input SINT_n,                   // real interrupt from NCR
    output reg int_sig = 0,         // interrupt out tu ZIII Bus
    input FCS_n,
    input SLAVE_n,
    input quickint_cycle,
    input MTCR_n,
    output vector_phase,
    output slave
);

    reg vector_assigned = 0;
    reg polled = 0;
    reg poll_done = 0;
    reg drive = 0;
    reg ack = 0;
    wire active = IORST_n && !FCS_n;

    // The controller supplies an address only during the poll. Remember
    // our response until /FCS ends even if the address pins change.
    always @(*) begin
        if (!active)
            polled = 0;
        else if (!poll_done && quickint_cycle && vector_assigned &&
                 int_sig && !DOE && DS0_n)
            polled = 1;
    end

    // /MTCR can be high for only 10 ns between phases. Release /SLAVE
    // directly and never treat our own poll response as a selection.
    always @(posedge MTCR_n or negedge active) begin
        if (!active)
            poll_done <= 0;
        else
            poll_done <= 1;
    end

    assign slave = polled && !poll_done && !MTCR_n;
    assign vector_phase = polled && poll_done && !MTCR_n &&
                          DOE && !DS0_n && !SLAVE_n;
    assign vector_read = drive && (intreg_cycle || vector_phase);
    assign dtack = ack && (intreg_cycle || vector_phase);

    // interrupt signal to ZIII Bus, can only change if FCS_n is inactive
    always @(*) begin
        if (!IORST_n) begin
            int_sig = 0;
        end else if (FCS_n) begin
            int_sig = !SINT_n;
        end
    end

    // Give read data a full clock to reach the bus before /DTACK.
    always @(negedge IORST_n or posedge clk) begin
        if (!IORST_n) begin
            dout <= 8'd24;
            vector_assigned <= 0;
            ack <= 0;
            drive <= 0;
        end else begin
            drive <= (intreg_cycle && DOE && READ) || vector_phase;
            ack <= vector_read;
            if (intreg_cycle && DOE && !READ && !DS0_n) begin
                dout <= din;
                vector_assigned <= set_reset;
                ack <= 1;
            end
        end
    end

endmodule
