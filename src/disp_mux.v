`timescale 1ns / 1ps

module disp_mux (
    input wire [3:0] state,
    input wire blink_fast,
    input wire blink_slow,
    // Board states (flattened 8x8 matrices)
    input wire [63:0] p1_ships,
    input wire [63:0] p2_ships,
    input wire [63:0] p1_hits,
    input wire [63:0] p2_hits,
    input wire [63:0] p1_misses,
    input wire [63:0] p2_misses,
    // Cursors & placements
    input wire [2:0] cx,
    input wire [2:0] cy,
    input wire [1:0] ship_id, // 0 = 2-cell, 1 = 3-cell, 2 = L-shape
    input wire [1:0] rot,     // 0, 1, 2, 3
    // Marquee pointer
    input wire [4:0] marquee_idx,
    // Swipe animation step
    input wire [3:0] swipe_col, // 0 to 8 (8 means fully swiped)
    // Output
    output reg [63:0] matrix_out
);

    // State Constants (matching Game Engine FSM)
    localparam STATE_BOOT_ANIM    = 4'd0;
    localparam STATE_P1_DEPLOY_S1 = 4'd1;
    localparam STATE_P1_DEPLOY_S2 = 4'd2;
    localparam STATE_P1_DEPLOY_S3 = 4'd3;
    localparam STATE_P1_FLASH     = 4'd4;
    localparam STATE_P2_DEPLOY_S1 = 4'd5;
    localparam STATE_P2_DEPLOY_S2 = 4'd6;
    localparam STATE_P2_DEPLOY_S3 = 4'd7;
    localparam STATE_P2_FLASH     = 4'd8;
    localparam STATE_P1_TURN      = 4'd9;
    localparam STATE_SWAP_TO_P2   = 4'd10;
    localparam STATE_P2_TURN      = 4'd11;
    localparam STATE_SWAP_TO_P1   = 4'd12;
    localparam STATE_P1_WIN       = 4'd13;
    localparam STATE_P2_WIN       = 4'd14;

    // Helper function to return character segments for scrolling text
    function [7:0] get_char;
        input [4:0] idx;
        begin
            case (idx)
                5'd8:  get_char = 8'h7C; // b (c, d, e, f, g)
                5'd9:  get_char = 8'h77; // A (a, b, c, e, f, g)
                5'd10: get_char = 8'h78; // t (d, e, f, g)
                5'd11: get_char = 8'h78; // t (d, e, f, g)
                5'd12: get_char = 8'h38; // L (d, e, f)
                5'd13: get_char = 8'h79; // E (a, d, e, f, g)
                5'd14: get_char = 8'h6D; // S (a, c, d, f, g)
                5'd15: get_char = 8'h76; // H (b, c, e, f, g)
                5'd16: get_char = 8'h30; // I (e, f)
                5'd17: get_char = 8'h73; // P (a, b, e, f, g)
                default: get_char = 8'h00; // blank
            endcase
        end
    endfunction

    // Helper function to determine if coordinates are part of the current deploying ship
    function is_placing_cell;
        input [2:0] x;
        input [2:0] y;
        input [2:0] cx;
        input [2:0] cy;
        input [1:0] s_id;
        input [1:0] s_rot;
        reg match;
        begin
            match = 1'b0;
            if (s_id == 2'd0) begin // 2-cell straight
                if (s_rot == 2'd0) begin
                    match = (x == cx && y == cy) || (x == cx + 1'b1 && y == cy);
                end else begin
                    match = (x == cx && y == cy) || (x == cx && y == cy + 1'b1);
                end
            end else if (s_id == 2'd1) begin // 3-cell straight
                if (s_rot == 2'd0) begin
                    match = (x == cx && y == cy) || (x == cx + 1'b1 && y == cy) || (x == cx + 2'd2 && y == cy);
                end else begin
                    match = (x == cx && y == cy) || (x == cx && y == cy + 1'b1) || (x == cx && y == cy + 2'd2);
                end
            end else if (s_id == 2'd2) begin // L-shape
                case (s_rot)
                    2'd0: match = (x == cx && y == cy) || (x == cx + 1'b1 && y == cy) || (x == cx && y == cy + 1'b1);
                    2'd1: match = (x == cx && y == cy) || (x == cx && y == cy + 1'b1) || (x == cx - 1'b1 && y == cy);
                    2'd2: match = (x == cx && y == cy) || (x == cx - 1'b1 && y == cy) || (x == cx && y == cy - 1'b1);
                    2'd3: match = (x == cx && y == cy) || (x == cx && y == cy - 1'b1) || (x == cx + 1'b1 && y == cy);
                endcase
            end
            is_placing_cell = match;
        end
    endfunction

    integer i;

    always @(*) begin
        matrix_out = 64'h0;
        case (state)
            STATE_BOOT_ANIM: begin
                matrix_out[7:0]   = get_char(marquee_idx);
                matrix_out[15:8]  = get_char(marquee_idx + 5'd1);
                matrix_out[23:16] = get_char(marquee_idx + 5'd2);
                matrix_out[31:24] = get_char(marquee_idx + 5'd3);
                matrix_out[39:32] = get_char(marquee_idx + 5'd4);
                matrix_out[47:40] = get_char(marquee_idx + 5'd5);
                matrix_out[55:48] = get_char(marquee_idx + 5'd6);
                matrix_out[63:56] = get_char(marquee_idx + 5'd7);
            end
            
            STATE_P1_DEPLOY_S1, STATE_P1_DEPLOY_S2, STATE_P1_DEPLOY_S3: begin
                for (i = 0; i < 8; i = i + 1) begin
                    matrix_out[i*8 +: 8] = p1_ships[i*8 +: 8];
                    if (blink_fast) begin
                        if (is_placing_cell(i[2:0], 3'd0, cx, cy, ship_id, rot)) matrix_out[i*8 + 0] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd1, cx, cy, ship_id, rot)) matrix_out[i*8 + 1] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd2, cx, cy, ship_id, rot)) matrix_out[i*8 + 2] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd3, cx, cy, ship_id, rot)) matrix_out[i*8 + 3] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd4, cx, cy, ship_id, rot)) matrix_out[i*8 + 4] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd5, cx, cy, ship_id, rot)) matrix_out[i*8 + 5] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd6, cx, cy, ship_id, rot)) matrix_out[i*8 + 6] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd7, cx, cy, ship_id, rot)) matrix_out[i*8 + 7] = 1'b1;
                    end
                end
            end

            STATE_P2_DEPLOY_S1, STATE_P2_DEPLOY_S2, STATE_P2_DEPLOY_S3: begin
                for (i = 0; i < 8; i = i + 1) begin
                    matrix_out[i*8 +: 8] = p2_ships[i*8 +: 8];
                    if (blink_fast) begin
                        if (is_placing_cell(i[2:0], 3'd0, cx, cy, ship_id, rot)) matrix_out[i*8 + 0] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd1, cx, cy, ship_id, rot)) matrix_out[i*8 + 1] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd2, cx, cy, ship_id, rot)) matrix_out[i*8 + 2] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd3, cx, cy, ship_id, rot)) matrix_out[i*8 + 3] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd4, cx, cy, ship_id, rot)) matrix_out[i*8 + 4] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd5, cx, cy, ship_id, rot)) matrix_out[i*8 + 5] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd6, cx, cy, ship_id, rot)) matrix_out[i*8 + 6] = 1'b1;
                        if (is_placing_cell(i[2:0], 3'd7, cx, cy, ship_id, rot)) matrix_out[i*8 + 7] = 1'b1;
                    end
                end
            end

            STATE_P1_FLASH, STATE_P2_FLASH: begin
                matrix_out = 64'hFFFFFFFFFFFFFFFF;
            end

            STATE_P1_TURN: begin
                for (i = 0; i < 8; i = i + 1) begin
                    matrix_out[i*8 +: 8] = p1_hits[i*8 +: 8] | (p1_misses[i*8 +: 8] & {8{blink_slow}});
                    if (blink_fast && (cx == i[2:0])) begin
                        matrix_out[i*8 + cy] = 1'b1;
                    end
                end
            end

            STATE_P2_TURN: begin
                for (i = 0; i < 8; i = i + 1) begin
                    matrix_out[i*8 +: 8] = p2_hits[i*8 +: 8] | (p2_misses[i*8 +: 8] & {8{blink_slow}});
                    if (blink_fast && (cx == i[2:0])) begin
                        matrix_out[i*8 + cy] = 1'b1;
                    end
                end
            end

            STATE_SWAP_TO_P2: begin
                for (i = 0; i < 8; i = i + 1) begin
                    if (i < swipe_col) begin
                        matrix_out[i*8 +: 8] = p2_hits[i*8 +: 8] | (p2_misses[i*8 +: 8] & {8{blink_slow}});
                    end else begin
                        matrix_out[i*8 +: 8] = 8'hFF;
                    end
                end
            end

            STATE_SWAP_TO_P1: begin
                for (i = 0; i < 8; i = i + 1) begin
                    if (i < swipe_col) begin
                        matrix_out[i*8 +: 8] = p1_hits[i*8 +: 8] | (p1_misses[i*8 +: 8] & {8{blink_slow}});
                    end else begin
                        matrix_out[i*8 +: 8] = 8'hFF;
                    end
                end
            end

            STATE_P1_WIN: begin
                // Show "- - - - L o 5 E"
                matrix_out[7:0]   = 8'h40; // -
                matrix_out[15:8]  = 8'h40; // -
                matrix_out[23:16] = 8'h40; // -
                matrix_out[31:24] = 8'h40; // -
                matrix_out[39:32] = 8'h38; // L
                matrix_out[47:40] = 8'h5C; // o
                matrix_out[55:48] = 8'h6D; // 5
                matrix_out[63:56] = 8'h79; // E
            end

            STATE_P2_WIN: begin
                // Show "L o 5 E - - - -"
                matrix_out[7:0]   = 8'h38; // L
                matrix_out[15:8]  = 8'h5C; // o
                matrix_out[23:16] = 8'h6D; // 5
                matrix_out[31:24] = 8'h79; // E
                matrix_out[39:32] = 8'h40; // -
                matrix_out[47:40] = 8'h40; // -
                matrix_out[55:48] = 8'h40; // -
                matrix_out[63:56] = 8'h40; // -
            end
            
            default: begin
                matrix_out = 64'h0;
            end
        endcase
    end
endmodule
