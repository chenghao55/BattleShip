`timescale 1ns / 1ps

module const_test (
    input wire clk,          // Clock pin (mapped but not used in logic)
    input wire btn_rst_n,    // Active-low CPU reset button (S6 Reset is active-low)
    input wire btn_u,        // Active-high buttons
    input wire btn_d,
    input wire btn_l,
    input wire btn_r,
    input wire btn_c,
    input wire [7:0] sw,    // Slide switches (added for constraints compatibility)
    output wire [15:0] led,  // LEDs
    output wire [7:0] an,    // 7-segment Anodes
    output wire [7:0] seg,   // 7-segment Cathodes (right 4-digit display)
    output wire [7:0] seg_left // 7-segment Cathodes (left 4-digit display)
);

    // 1. Dynamic Visual Test: Multiplexed Display showing 1-8 from left to right
    reg [19:0] clk_cnt;
    always @(posedge clk or negedge btn_rst_n) begin
        if (!btn_rst_n)
            clk_cnt <= 20'd0;
        else
            clk_cnt <= clk_cnt + 1'b1;
    end
    
    wire [1:0] scan_sel = clk_cnt[16:15]; // Scan select at ~3kHz (750Hz per digit)
    reg [7:0] an_reg;
    reg [7:0] seg_reg;
    reg [7:0] seg_left_reg;
    
    always @(*) begin
        case (scan_sel)
            2'd0: begin
                an_reg = 8'b00010001; // Enable AN3 (Digit 3) and AN7 (Digit 7)
                seg_reg = 8'h6D;      // Digit 3 shows '5'
                seg_left_reg = 8'h06; // Digit 7 shows '1'
            end
            2'd1: begin
                an_reg = 8'b00100010; // Enable AN2 (Digit 2) and AN6 (Digit 6)
                seg_reg = 8'h7D;      // Digit 2 shows '6'
                seg_left_reg = 8'h5B; // Digit 6 shows '2'
            end
            2'd2: begin
                an_reg = 8'b01000100; // Enable AN1 (Digit 1) and AN5 (Digit 5)
                seg_reg = 8'h07;      // Digit 1 shows '7'
                seg_left_reg = 8'h4F; // Digit 5 shows '3'
            end
            2'd3: begin
                an_reg = 8'b10001000; // Enable AN0 (Digit 0) and AN4 (Digit 4)
                seg_reg = 8'h7F;      // Digit 0 shows '8'
                seg_left_reg = 8'h66; // Digit 4 shows '4'
            end
        endcase
    end
    
    assign an = an_reg;
    assign seg = seg_reg;
    assign seg_left = seg_left_reg;

    // Top 10 LEDs (LED15 to LED6) are permanently ON (active-high, 1 = ON)
    assign led[15:6] = 10'b1111111111;

    // 2. Dynamic Input Test: Button State Mapping
    // The bottom 6 LEDs show the physical states of the buttons directly.
    assign led[0] = btn_u;       // Light ON when Up (S2) is pressed
    assign led[1] = btn_d;       // Light ON when Down (S0) is pressed
    assign led[2] = btn_l;       // Light ON when Left (S3) is pressed
    assign led[3] = btn_r;       // Light ON when Right (S1) is pressed
    assign led[4] = btn_c;       // Light ON when Center (S4) is pressed
    assign led[5] = btn_rst_n;   // Light ON by default, turns OFF when S6 Reset is pressed

endmodule
