`timescale 1ns / 1ps

module seven_seg_displayer (
    input wire clk,
    input wire rst_n,
    input wire tick_1khz,
    input wire [63:0] matrix_in,
    output reg [7:0] an,
    output reg [7:0] seg
);
    reg [2:0] digit_sel;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            digit_sel <= 3'd0;
            an <= 8'hFF;
            seg <= 8'hFF;
        end else if (tick_1khz) begin
            digit_sel <= digit_sel + 1'b1;
            
            // Set active anode (active low selection for AN0 to AN7)
            case (digit_sel)
                3'd0: an <= 8'b11111110; // AN0 (Rightmost)
                3'd1: an <= 8'b11111101; // AN1
                3'd2: an <= 8'b11111011; // AN2
                3'd3: an <= 8'b11110111; // AN3
                3'd4: an <= 8'b11101111; // AN4
                3'd5: an <= 8'b11011111; // AN5
                3'd6: an <= 8'b10111111; // AN6
                3'd7: an <= 8'b01111111; // AN7 (Leftmost)
            endcase
            
            // Map digit selector to the corresponding matrix column.
            // Digit 0 (AN0, rightmost) corresponds to Column 7 (matrix_in[63:56]).
            // Digit 7 (AN7, leftmost) corresponds to Column 0 (matrix_in[7:0]).
            // The segment cathodes are active-low, so we invert the matrix data bits.
            case (digit_sel)
                3'd0: seg <= ~matrix_in[63:56]; // Column 7
                3'd1: seg <= ~matrix_in[55:48]; // Column 6
                3'd2: seg <= ~matrix_in[47:40]; // Column 5
                3'd3: seg <= ~matrix_in[39:32]; // Column 4
                3'd4: seg <= ~matrix_in[31:24]; // Column 3
                3'd5: seg <= ~matrix_in[23:16]; // Column 2
                3'd6: seg <= ~matrix_in[15:8];  // Column 1
                3'd7: seg <= ~matrix_in[7:0];   // Column 0
            endcase
        end
    end
endmodule
