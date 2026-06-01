`timescale 1ns / 1ps

module seven_seg_displayer (
    input wire clk,
    input wire rst_n,
    input wire tick_1khz, // Not used anymore as we generate a safer internal scan clock with blanking
    input wire [63:0] matrix_in,
    output reg [7:0] an,
    output reg [7:0] seg,
    output reg [7:0] seg_left
);
    // Divide 100MHz clock to get a scan rate with blanking
    // clk_div[14] toggles at ~3050Hz, providing ~1.5kHz blank/active transitions (flicker-free)
    reg [16:0] clk_div;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            clk_div <= 17'd0;
        end else begin
            clk_div <= clk_div + 1'b1;
        end
    end
    
    reg clk_div_reg;
    always @(posedge clk) begin
        clk_div_reg <= clk_div[14];
    end
    wire tick_scan = clk_div[14] && !clk_div_reg;

    reg [2:0] scan_state; // scan_state[0] is blank/active phase, scan_state[2:1] is digit index
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            scan_state <= 3'd0;
            an         <= 8'h00; // Turn off anodes (active-high or active-low depending on layout, here 0 turns off)
            seg        <= 8'h00;
            seg_left   <= 8'h00;
        end else if (tick_scan) begin
            scan_state <= scan_state + 1'b1;
            if (scan_state[0] == 1'b1) begin
                // Blank phase: Turn off all anodes to prevent ghosting between digit switches
                an <= 8'b00000000;
            end else begin
                // Active phase: Set segments and enable target anodes
                case (scan_state[2:1])
                    2'd0: begin
                        an <= 8'b00010001; // Enable AN3 and AN7
                        seg <= matrix_in[39:32];
                        seg_left <= matrix_in[7:0];
                    end
                    2'd1: begin
                        an <= 8'b00100010; // Enable AN2 and AN6
                        seg <= matrix_in[47:40];
                        seg_left <= matrix_in[15:8];
                    end
                    2'd2: begin
                        an <= 8'b01000100; // Enable AN1 and AN5
                        seg <= matrix_in[55:48];
                        seg_left <= matrix_in[23:16];
                    end
                    2'd3: begin
                        an <= 8'b10001000; // Enable AN0 and AN4
                        seg <= matrix_in[63:56];
                        seg_left <= matrix_in[31:24];
                    end
                endcase
            end
        end
    end
endmodule
