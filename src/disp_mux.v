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

    // Function to map 8-bit logical grid rows to physical 7-segment display cathodes
    function [7:0] to_physical;
        input [7:0] logical;
        begin
            to_physical = 8'h00;
            to_physical[0] = logical[0]; // CA (A) -> logical[0]
            to_physical[1] = logical[5]; // CB (B) -> logical[5]
            to_physical[2] = logical[6]; // CC (C) -> logical[6]
            to_physical[3] = logical[2]; // CD (D) -> logical[2]
            to_physical[4] = logical[4]; // CE (E) -> logical[4]
            to_physical[5] = logical[3]; // CF (F) -> logical[3]
            to_physical[6] = logical[1]; // CG (G) -> logical[1]
            to_physical[7] = logical[7]; // DP -> logical[7]
        end
    endfunction

    wire [2:0] target_seg = (rot[0] == 1'b0) ? cy : // Horizontal: A(0), G(1), D(2)
                            (rot[1] == 1'b0) ? ((cy == 3'd0) ? 3'd5 : 3'd6) : // Vertical Right: B(5), C(6)
                                               ((cy == 3'd0) ? 3'd3 : 3'd4);  // Vertical Left: F(3), E(4)

    reg [63:0] p1_temp_ships;
    reg [63:0] p2_temp_ships;

    // Player 1 ship placement preview generator
    always @(*) begin
        p1_temp_ships = p1_ships;
        if (blink_fast && (state == STATE_P1_DEPLOY_S1 || state == STATE_P1_DEPLOY_S2 || state == STATE_P1_DEPLOY_S3)) begin
            if (ship_id == 2'd0) begin
                if (rot[0] == 1'b0) begin
                    p1_temp_ships[cx*8 + cy] = 1'b1;
                    p1_temp_ships[(cx+1)*8 + cy] = 1'b1;
                end else if (rot == 2'd1) begin // Vertical Right (BC) -> 5 and 6
                    p1_temp_ships[cx*8 + 5] = 1'b1;
                    p1_temp_ships[cx*8 + 6] = 1'b1;
                end else begin // rot == 2'd3, Vertical Left (FE) -> 3 and 4
                    p1_temp_ships[cx*8 + 3] = 1'b1;
                    p1_temp_ships[cx*8 + 4] = 1'b1;
                end
            end else if (ship_id == 2'd1) begin
                // S2 is always horizontal
                p1_temp_ships[cx*8 + cy] = 1'b1;
                p1_temp_ships[(cx+1)*8 + cy] = 1'b1;
                p1_temp_ships[(cx+2)*8 + cy] = 1'b1;
            end else if (ship_id == 2'd2) begin
                case (rot)
                    2'd0: begin // FED -> 3, 4, 2
                        p1_temp_ships[cx*8 + 3] = 1'b1;
                        p1_temp_ships[cx*8 + 4] = 1'b1;
                        p1_temp_ships[cx*8 + 2] = 1'b1;
                    end
                    2'd1: begin // ABC -> 0, 5, 6
                        p1_temp_ships[cx*8 + 0] = 1'b1;
                        p1_temp_ships[cx*8 + 5] = 1'b1;
                        p1_temp_ships[cx*8 + 6] = 1'b1;
                    end
                    2'd2: begin // AFE -> 0, 3, 4
                        p1_temp_ships[cx*8 + 0] = 1'b1;
                        p1_temp_ships[cx*8 + 3] = 1'b1;
                        p1_temp_ships[cx*8 + 4] = 1'b1;
                    end
                    2'd3: begin // BCD -> 5, 6, 2
                        p1_temp_ships[cx*8 + 5] = 1'b1;
                        p1_temp_ships[cx*8 + 6] = 1'b1;
                        p1_temp_ships[cx*8 + 2] = 1'b1;
                    end
                endcase
            end
        end
    end

    // Player 2 ship placement preview generator
    always @(*) begin
        p2_temp_ships = p2_ships;
        if (blink_fast && (state == STATE_P2_DEPLOY_S1 || state == STATE_P2_DEPLOY_S2 || state == STATE_P2_DEPLOY_S3)) begin
            if (ship_id == 2'd0) begin
                if (rot[0] == 1'b0) begin
                    p2_temp_ships[cx*8 + cy] = 1'b1;
                    p2_temp_ships[(cx+1)*8 + cy] = 1'b1;
                end else if (rot == 2'd1) begin // Vertical Right (BC) -> 5 and 6
                    p2_temp_ships[cx*8 + 5] = 1'b1;
                    p2_temp_ships[cx*8 + 6] = 1'b1;
                end else begin // rot == 2'd3, Vertical Left (FE) -> 3 and 4
                    p2_temp_ships[cx*8 + 3] = 1'b1;
                    p2_temp_ships[cx*8 + 4] = 1'b1;
                end
            end else if (ship_id == 2'd1) begin
                // S2 is always horizontal
                p2_temp_ships[cx*8 + cy] = 1'b1;
                p2_temp_ships[(cx+1)*8 + cy] = 1'b1;
                p2_temp_ships[(cx+2)*8 + cy] = 1'b1;
            end else if (ship_id == 2'd2) begin
                case (rot)
                    2'd0: begin // FED -> 3, 4, 2
                        p2_temp_ships[cx*8 + 3] = 1'b1;
                        p2_temp_ships[cx*8 + 4] = 1'b1;
                        p2_temp_ships[cx*8 + 2] = 1'b1;
                    end
                    2'd1: begin // ABC -> 0, 5, 6
                        p2_temp_ships[cx*8 + 0] = 1'b1;
                        p2_temp_ships[cx*8 + 5] = 1'b1;
                        p2_temp_ships[cx*8 + 6] = 1'b1;
                    end
                    2'd2: begin // AFE -> 0, 3, 4
                        p2_temp_ships[cx*8 + 0] = 1'b1;
                        p2_temp_ships[cx*8 + 3] = 1'b1;
                        p2_temp_ships[cx*8 + 4] = 1'b1;
                    end
                    2'd3: begin // BCD -> 5, 6, 2
                        p2_temp_ships[cx*8 + 5] = 1'b1;
                        p2_temp_ships[cx*8 + 6] = 1'b1;
                        p2_temp_ships[cx*8 + 2] = 1'b1;
                    end
                endcase
            end
        end
    end

    integer i;
    reg [7:0] logical_col;
    reg [7:0] col0_logical;

    always @(*) begin
        matrix_out = 64'h0;
        
        // Determine what is displayed on the leftmost digit (column 0)
        col0_logical = 8'h00;
        case (state)
            STATE_P1_DEPLOY_S1, STATE_P1_DEPLOY_S2, STATE_P1_DEPLOY_S3: begin
                col0_logical = 8'h60; // '1' (B and C)
            end
            STATE_P2_DEPLOY_S1, STATE_P2_DEPLOY_S2, STATE_P2_DEPLOY_S3: begin
                col0_logical = 8'h37; // '2' (A, B, G, E, D)
            end
            STATE_P1_TURN: begin
                col0_logical = 8'h60; // '1'
            end
            STATE_P2_TURN: begin
                col0_logical = 8'h37; // '2'
            end
            STATE_SWAP_TO_P1: begin
                col0_logical = 8'h60; // '1'
            end
            STATE_SWAP_TO_P2: begin
                col0_logical = 8'h37; // '2'
            end
            default: begin
                col0_logical = 8'h00;
            end
        endcase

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
                matrix_out[7:0] = to_physical(col0_logical);
                for (i = 1; i < 8; i = i + 1) begin
                    matrix_out[i*8 +: 8] = to_physical(p1_temp_ships[i*8 +: 8]);
                end
            end
            
            STATE_P2_DEPLOY_S1, STATE_P2_DEPLOY_S2, STATE_P2_DEPLOY_S3: begin
                matrix_out[7:0] = to_physical(col0_logical);
                for (i = 1; i < 8; i = i + 1) begin
                    matrix_out[i*8 +: 8] = to_physical(p2_temp_ships[i*8 +: 8]);
                end
            end

            STATE_P1_FLASH, STATE_P2_FLASH: begin
                matrix_out = 64'hFFFFFFFFFFFFFFFF;
            end

            STATE_P1_TURN: begin
                matrix_out[7:0] = to_physical(col0_logical);
                for (i = 1; i < 8; i = i + 1) begin
                    logical_col = p1_hits[i*8 +: 8] | (p1_misses[i*8 +: 8] & {8{blink_slow}});
                    if (blink_fast && (cx == i[2:0])) begin
                        logical_col[target_seg] = 1'b1;
                    end
                    matrix_out[i*8 +: 8] = to_physical(logical_col);
                end
            end

            STATE_P2_TURN: begin
                matrix_out[7:0] = to_physical(col0_logical);
                for (i = 1; i < 8; i = i + 1) begin
                    logical_col = p2_hits[i*8 +: 8] | (p2_misses[i*8 +: 8] & {8{blink_slow}});
                    if (blink_fast && (cx == i[2:0])) begin
                        logical_col[target_seg] = 1'b1;
                    end
                    matrix_out[i*8 +: 8] = to_physical(logical_col);
                end
            end

            STATE_SWAP_TO_P2: begin
                matrix_out[7:0] = to_physical(col0_logical);
                for (i = 1; i < 8; i = i + 1) begin
                    if (i < swipe_col) begin
                        logical_col = p2_hits[i*8 +: 8] | (p2_misses[i*8 +: 8] & {8{blink_slow}});
                    end else begin
                        logical_col = 8'hFF;
                    end
                    matrix_out[i*8 +: 8] = to_physical(logical_col);
                end
            end

            STATE_SWAP_TO_P1: begin
                matrix_out[7:0] = to_physical(col0_logical);
                for (i = 1; i < 8; i = i + 1) begin
                    if (i < swipe_col) begin
                        logical_col = p1_hits[i*8 +: 8] | (p1_misses[i*8 +: 8] & {8{blink_slow}});
                    end else begin
                        logical_col = 8'hFF;
                    end
                    matrix_out[i*8 +: 8] = to_physical(logical_col);
                end
            end

            STATE_P1_WIN: begin
                // Show "- - - - L O S E"
                matrix_out[7:0]   = 8'h40; // -
                matrix_out[15:8]  = 8'h40; // -
                matrix_out[23:16] = 8'h40; // -
                matrix_out[31:24] = 8'h40; // -
                matrix_out[39:32] = 8'h38; // L
                matrix_out[47:40] = 8'h3F; // O
                matrix_out[55:48] = 8'h6D; // S (5)
                matrix_out[63:56] = 8'h79; // E
            end

            STATE_P2_WIN: begin
                // Show "L O S E - - - -"
                matrix_out[7:0]   = 8'h38; // L
                matrix_out[15:8]  = 8'h3F; // O
                matrix_out[23:16] = 8'h6D; // S (5)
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
