`timescale 1ns / 1ps

module game_engine (
    input wire clk,
    input wire rst_n,
    // Buttons (debounced single-cycle pulses)
    input wire btn_u_pulse,
    input wire btn_d_pulse,
    input wire btn_l_pulse,
    input wire btn_r_pulse,
    input wire btn_c_pulse,
    // Slide switches for rotation
    input wire [1:0] sw_rot,
    // Timers
    input wire tick_10hz,
    input wire tick_1hz,
    // Engine State Outputs
    output reg [3:0] state_out,
    output wire [63:0] p1_ships_flat,
    output wire [63:0] p2_ships_flat,
    output wire [63:0] p1_hits_flat,
    output wire [63:0] p2_hits_flat,
    output wire [63:0] p1_misses_flat,
    output wire [63:0] p2_misses_flat,
    output reg [2:0] cx_out,
    output reg [2:0] cy_out,
    output reg [1:0] ship_id_out,
    output reg [1:0] rot_out,
    output reg [3:0] p1_health_out,
    output reg [3:0] p2_health_out,
    output reg [4:0] marquee_idx_out,
    output reg [3:0] swipe_col_out
);

    // State Constants
    localparam STATE_BOOT_ANIM    = 4'd0;
    localparam STATE_P1_DEPLOY_S1 = 4'd1; // 2-cell straight
    localparam STATE_P1_DEPLOY_S2 = 4'd2; // 3-cell straight
    localparam STATE_P1_DEPLOY_S3 = 4'd3; // L-shape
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

    // Internal registers
    reg [63:0] p1_ships;
    reg [63:0] p2_ships;
    reg [63:0] p1_hits;
    reg [63:0] p2_hits;
    reg [63:0] p1_misses;
    reg [63:0] p2_misses;

    reg [3:0] state;
    reg [2:0] cx, cy;
    reg [1:0] ship_id;

    // Switch-based rotation logic:
    // Straight ship (S1): sw_rot[0] (0 = Horiz, 1 = Vert)
    // Straight ship (S2): Always Horizontal (no vertical ship)
    // L-ship (S3): sw_rot (4 orientations)
    wire [1:0] rot = (ship_id == 2'd2 || ship_id == 2'd0) ? sw_rot : 2'd0;
    wire [2:0] target_seg = (rot[0] == 1'b0) ? cy : // Horizontal: A(0), G(1), D(2)
                            (rot[1] == 1'b0) ? ((cy == 3'd0) ? 3'd5 : 3'd6) : // Vertical Right: B(5), C(6)
                                               ((cy == 3'd0) ? 3'd3 : 3'd4);  // Vertical Left: F(3), E(4)
    wire [2:0] max_cx = (state == STATE_P1_DEPLOY_S1 || state == STATE_P2_DEPLOY_S1) ? (rot[0] == 1'b0 ? 3'd6 : 3'd7) :
                        (state == STATE_P1_DEPLOY_S2 || state == STATE_P2_DEPLOY_S2) ? 3'd5 :
                                                                                       3'd7;
    reg [3:0] p1_health;
    reg [3:0] p2_health;
    reg [4:0] marquee_idx;
    reg [3:0] swipe_col;
    reg [7:0] delay_timer;

    // Flat assignments for module output
    assign p1_ships_flat  = p1_ships;
    assign p2_ships_flat  = p2_ships;
    assign p1_hits_flat   = p1_hits;
    assign p2_hits_flat   = p2_hits;
    assign p1_misses_flat = p1_misses;
    assign p2_misses_flat = p2_misses;

    // Expose internal registers to outputs
    always @(*) begin
        state_out       = state;
        cx_out          = cx;
        cy_out          = cy;
        rot_out         = rot;
        ship_id_out     = ship_id;
        p1_health_out   = p1_health;
        p2_health_out   = p2_health;
        marquee_idx_out = marquee_idx;
        swipe_col_out   = swipe_col;
    end

    // Combinational checks for placement validations
    reg p1_overlap;
    always @(*) begin
        p1_overlap = 1'b0;
        if (state == STATE_P1_DEPLOY_S1) begin
            if (rot[0] == 1'b0) begin
                p1_overlap = p1_ships[cx*8 + cy] || p1_ships[(cx+1)*8 + cy];
            end else if (rot == 2'd1) begin
                p1_overlap = p1_ships[cx*8 + 5] || p1_ships[cx*8 + 6];
            end else begin
                p1_overlap = p1_ships[cx*8 + 3] || p1_ships[cx*8 + 4];
            end
        end else if (state == STATE_P1_DEPLOY_S2) begin
            p1_overlap = p1_ships[cx*8 + cy] || p1_ships[(cx+1)*8 + cy] || p1_ships[(cx+2)*8 + cy];
        end else if (state == STATE_P1_DEPLOY_S3) begin
            case (rot)
                2'd0: p1_overlap = p1_ships[cx*8 + 3] || p1_ships[cx*8 + 4] || p1_ships[cx*8 + 2];
                2'd1: p1_overlap = p1_ships[cx*8 + 0] || p1_ships[cx*8 + 5] || p1_ships[cx*8 + 6];
                2'd2: p1_overlap = p1_ships[cx*8 + 0] || p1_ships[cx*8 + 3] || p1_ships[cx*8 + 4];
                2'd3: p1_overlap = p1_ships[cx*8 + 5] || p1_ships[cx*8 + 6] || p1_ships[cx*8 + 2];
            endcase
        end
    end

    reg p2_overlap;
    always @(*) begin
        p2_overlap = 1'b0;
        if (state == STATE_P2_DEPLOY_S1) begin
            if (rot[0] == 1'b0) begin
                p2_overlap = p2_ships[cx*8 + cy] || p2_ships[(cx+1)*8 + cy];
            end else if (rot == 2'd1) begin
                p2_overlap = p2_ships[cx*8 + 5] || p2_ships[cx*8 + 6];
            end else begin
                p2_overlap = p2_ships[cx*8 + 3] || p2_ships[cx*8 + 4];
            end
        end else if (state == STATE_P2_DEPLOY_S2) begin
            p2_overlap = p2_ships[cx*8 + cy] || p2_ships[(cx+1)*8 + cy] || p2_ships[(cx+2)*8 + cy];
        end else if (state == STATE_P2_DEPLOY_S3) begin
            case (rot)
                2'd0: p2_overlap = p2_ships[cx*8 + 3] || p2_ships[cx*8 + 4] || p2_ships[cx*8 + 2];
                2'd1: p2_overlap = p2_ships[cx*8 + 0] || p2_ships[cx*8 + 5] || p2_ships[cx*8 + 6];
                2'd2: p2_overlap = p2_ships[cx*8 + 0] || p2_ships[cx*8 + 3] || p2_ships[cx*8 + 4];
                2'd3: p2_overlap = p2_ships[cx*8 + 5] || p2_ships[cx*8 + 6] || p2_ships[cx*8 + 2];
            endcase
        end
    end

    reg p1_placement_valid;
    reg p2_placement_valid;

    always @(*) begin
        p1_placement_valid = 1'b0;
        if (!p1_overlap) begin
            if (state == STATE_P1_DEPLOY_S1) begin // 2-cell
                if (rot[0] == 1'b0) begin
                    if (cx >= 3'd1 && cx <= 3'd6 && cy <= 3'd2) begin
                        p1_placement_valid = 1'b1;
                    end
                end else begin
                    if (cx >= 3'd1 && cx <= 3'd7) begin
                        p1_placement_valid = 1'b1;
                    end
                end
            end else if (state == STATE_P1_DEPLOY_S2) begin // 3-cell
                if (cx >= 3'd1 && cx <= 3'd5 && cy <= 3'd2) begin
                    p1_placement_valid = 1'b1;
                end
            end else if (state == STATE_P1_DEPLOY_S3) begin // L-shape
                if (cx >= 3'd1 && cx <= 3'd7) begin
                    p1_placement_valid = 1'b1;
                end
            end
        end
    end

    always @(*) begin
        p2_placement_valid = 1'b0;
        if (!p2_overlap) begin
            if (state == STATE_P2_DEPLOY_S1) begin // 2-cell
                if (rot[0] == 1'b0) begin
                    if (cx >= 3'd1 && cx <= 3'd6 && cy <= 3'd2) begin
                        p2_placement_valid = 1'b1;
                    end
                end else begin
                    if (cx >= 3'd1 && cx <= 3'd7) begin
                        p2_placement_valid = 1'b1;
                    end
                end
            end else if (state == STATE_P2_DEPLOY_S2) begin // 3-cell
                if (cx >= 3'd1 && cx <= 3'd5 && cy <= 3'd2) begin
                    p2_placement_valid = 1'b1;
                end
            end else if (state == STATE_P2_DEPLOY_S3) begin // L-shape
                if (cx >= 3'd1 && cx <= 3'd7) begin
                    p2_placement_valid = 1'b1;
                end
            end
        end
    end

    // FSM State Updates
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= STATE_BOOT_ANIM;
            p1_ships     <= 64'h0;
            p2_ships     <= 64'h0;
            p1_hits      <= 64'h0;
            p2_hits      <= 64'h0;
            p1_misses    <= 64'h0;
            p2_misses    <= 64'h0;
            cx           <= 3'd4;
            cy           <= 3'd1;
            ship_id      <= 2'd0;
            p1_health    <= 4'd0;
            p2_health    <= 4'd0;
            marquee_idx  <= 5'd0;
            swipe_col    <= 4'd0;
            delay_timer  <= 8'd0;
        end else begin
            if (cx > max_cx) cx <= max_cx;
            case (state)
                STATE_BOOT_ANIM: begin
                    // Scroll text marquee
                    if (tick_10hz) begin
                        if (marquee_idx >= 5'd18) begin
                            marquee_idx <= 5'd0;
                        end else begin
                            marquee_idx <= marquee_idx + 1'b1;
                        end
                    end
                    // Transition on any button press
                    if (btn_u_pulse || btn_d_pulse || btn_l_pulse || btn_r_pulse || btn_c_pulse) begin
                        state        <= STATE_P1_DEPLOY_S1;
                        p1_ships     <= 64'h0;
                        p2_ships     <= 64'h0;
                        p1_hits      <= 64'h0;
                        p2_hits      <= 64'h0;
                        p1_misses    <= 64'h0;
                        p2_misses    <= 64'h0;
                        cx           <= 3'd4;
                        cy           <= 3'd1;
                        ship_id      <= 2'd0;
                        p1_health    <= 4'd0;
                        p2_health    <= 4'd0;
                    end
                end

                STATE_P1_DEPLOY_S1, STATE_P1_DEPLOY_S2, STATE_P1_DEPLOY_S3: begin
                    if (((ship_id == 2'd0 && rot[0] == 1'b1) || (ship_id == 2'd2)) && cy != 3'd0) begin
                        cy <= 3'd0;
                    end
                    // Navigation & orientation updates
                    if (btn_l_pulse) begin
                        if (cx <= 3'd1) cx <= max_cx; else cx <= cx - 1'b1;
                    end else if (btn_r_pulse) begin
                        if (cx >= max_cx) cx <= 3'd1; else cx <= cx + 1'b1;
                    end else if (btn_u_pulse) begin
                        if ((ship_id == 2'd0 && rot[0] == 1'b1) || (ship_id == 2'd2)) cy <= 3'd0;
                        else if (cy == 3'd0) cy <= 3'd2;
                        else cy <= cy - 1'b1;
                    end else if (btn_d_pulse) begin
                        if ((ship_id == 2'd0 && rot[0] == 1'b1) || (ship_id == 2'd2)) cy <= 3'd0;
                        else if (cy == 3'd2) cy <= 3'd0;
                        else cy <= cy + 1'b1;
                    end

                    // Placement action
                    if (btn_c_pulse && p1_placement_valid) begin
                        if (state == STATE_P1_DEPLOY_S1) begin
                            if (rot[0] == 1'b0) begin
                                p1_ships[cx*8 + cy] <= 1'b1;
                                p1_ships[(cx+1)*8 + cy] <= 1'b1;
                            end else if (rot == 2'd1) begin // Vertical Right (BC) -> 5 and 6
                                p1_ships[cx*8 + 5] <= 1'b1;
                                p1_ships[cx*8 + 6] <= 1'b1;
                            end else begin // rot == 2'd3, Vertical Left (FE) -> 3 and 4
                                p1_ships[cx*8 + 3] <= 1'b1;
                                p1_ships[cx*8 + 4] <= 1'b1;
                            end
                            state   <= STATE_P1_DEPLOY_S2;
                            cx      <= 3'd4; cy <= 3'd1; ship_id <= 2'd1;
                        end else if (state == STATE_P1_DEPLOY_S2) begin
                            // S2 is always horizontal
                            p1_ships[cx*8 + cy] <= 1'b1;
                            p1_ships[(cx+1)*8 + cy] <= 1'b1;
                            p1_ships[(cx+2)*8 + cy] <= 1'b1;
                            state   <= STATE_P1_DEPLOY_S3;
                            cx      <= 3'd4; cy <= 3'd0; ship_id <= 2'd2;
                        end else if (state == STATE_P1_DEPLOY_S3) begin
                            case (rot)
                                2'd0: begin // FED -> 3, 4, 2
                                    p1_ships[cx*8 + 3] <= 1'b1;
                                    p1_ships[cx*8 + 4] <= 1'b1;
                                    p1_ships[cx*8 + 2] <= 1'b1;
                                end
                                2'd1: begin // ABC -> 0, 5, 6
                                    p1_ships[cx*8 + 0] <= 1'b1;
                                    p1_ships[cx*8 + 5] <= 1'b1;
                                    p1_ships[cx*8 + 6] <= 1'b1;
                                end
                                2'd2: begin // AFE -> 0, 3, 4
                                    p1_ships[cx*8 + 0] <= 1'b1;
                                    p1_ships[cx*8 + 3] <= 1'b1;
                                    p1_ships[cx*8 + 4] <= 1'b1;
                                end
                                2'd3: begin // BCD -> 5, 6, 2
                                    p1_ships[cx*8 + 5] <= 1'b1;
                                    p1_ships[cx*8 + 6] <= 1'b1;
                                    p1_ships[cx*8 + 2] <= 1'b1;
                                end
                            endcase
                            state       <= STATE_P1_FLASH;
                            delay_timer <= 8'd0;
                        end
                    end
                end

                STATE_P1_FLASH: begin
                    if (tick_10hz) begin
                        if (delay_timer >= 8'd14) begin // 1.5 seconds
                            state   <= STATE_P2_DEPLOY_S1;
                            cx      <= 3'd3; cy <= 3'd1; ship_id <= 2'd0;
                        end else begin
                            delay_timer <= delay_timer + 1'b1;
                        end
                    end
                end

                STATE_P2_DEPLOY_S1, STATE_P2_DEPLOY_S2, STATE_P2_DEPLOY_S3: begin
                    if (((ship_id == 2'd0 && rot[0] == 1'b1) || (ship_id == 2'd2)) && cy != 3'd0) begin
                        cy <= 3'd0;
                    end
                    // Navigation & orientation updates
                    if (btn_l_pulse) begin
                        if (cx <= 3'd1) cx <= max_cx; else cx <= cx - 1'b1;
                    end else if (btn_r_pulse) begin
                        if (cx >= max_cx) cx <= 3'd1; else cx <= cx + 1'b1;
                    end else if (btn_u_pulse) begin
                        if ((ship_id == 2'd0 && rot[0] == 1'b1) || (ship_id == 2'd2)) cy <= 3'd0;
                        else if (cy == 3'd0) cy <= 3'd2;
                        else cy <= cy - 1'b1;
                    end else if (btn_d_pulse) begin
                        if ((ship_id == 2'd0 && rot[0] == 1'b1) || (ship_id == 2'd2)) cy <= 3'd0;
                        else if (cy == 3'd2) cy <= 3'd0;
                        else cy <= cy + 1'b1;
                    end

                    // Placement action
                    if (btn_c_pulse && p2_placement_valid) begin
                        if (state == STATE_P2_DEPLOY_S1) begin
                            if (rot[0] == 1'b0) begin
                                p2_ships[cx*8 + cy] <= 1'b1;
                                p2_ships[(cx+1)*8 + cy] <= 1'b1;
                            end else if (rot == 2'd1) begin // Vertical Right (BC) -> 5 and 6
                                p2_ships[cx*8 + 5] <= 1'b1;
                                p2_ships[cx*8 + 6] <= 1'b1;
                            end else begin // rot == 2'd3, Vertical Left (FE) -> 3 and 4
                                p2_ships[cx*8 + 3] <= 1'b1;
                                p2_ships[cx*8 + 4] <= 1'b1;
                            end
                            state   <= STATE_P2_DEPLOY_S2;
                            cx      <= 3'd4; cy <= 3'd1; ship_id <= 2'd1;
                        end else if (state == STATE_P2_DEPLOY_S2) begin
                            // S2 is always horizontal
                            p2_ships[cx*8 + cy] <= 1'b1;
                            p2_ships[(cx+1)*8 + cy] <= 1'b1;
                            p2_ships[(cx+2)*8 + cy] <= 1'b1;
                            state   <= STATE_P2_DEPLOY_S3;
                            cx      <= 3'd4; cy <= 3'd0; ship_id <= 2'd2;
                        end else if (state == STATE_P2_DEPLOY_S3) begin
                            case (rot)
                                2'd0: begin // FED -> 3, 4, 2
                                    p2_ships[cx*8 + 3] <= 1'b1;
                                    p2_ships[cx*8 + 4] <= 1'b1;
                                    p2_ships[cx*8 + 2] <= 1'b1;
                                end
                                2'd1: begin // ABC -> 0, 5, 6
                                    p2_ships[cx*8 + 0] <= 1'b1;
                                    p2_ships[cx*8 + 5] <= 1'b1;
                                    p2_ships[cx*8 + 6] <= 1'b1;
                                end
                                2'd2: begin // AFE -> 0, 3, 4
                                    p2_ships[cx*8 + 0] <= 1'b1;
                                    p2_ships[cx*8 + 3] <= 1'b1;
                                    p2_ships[cx*8 + 4] <= 1'b1;
                                end
                                2'd3: begin // BCD -> 5, 6, 2
                                    p2_ships[cx*8 + 5] <= 1'b1;
                                    p2_ships[cx*8 + 6] <= 1'b1;
                                    p2_ships[cx*8 + 2] <= 1'b1;
                                end
                            endcase
                            state       <= STATE_P2_FLASH;
                            delay_timer <= 8'd0;
                        end
                    end
                end

                STATE_P2_FLASH: begin
                    if (tick_10hz) begin
                        if (delay_timer >= 8'd14) begin // 1.5 seconds
                            state       <= STATE_P1_TURN;
                            cx          <= 3'd4;
                            cy          <= 3'd1;
                            p1_health   <= 4'd8;
                            p2_health   <= 4'd8;
                        end else begin
                            delay_timer <= delay_timer + 1'b1;
                        end
                    end
                end

                // PLAYER 1 BATTLE ROUND
                STATE_P1_TURN: begin
                    if (rot[0] == 1'b1 && cy == 3'd2) begin
                        cy <= 3'd0;
                    end
                    // Move aiming cursor
                    if (btn_l_pulse) begin
                        if (cx <= 3'd1) cx <= max_cx; else cx <= cx - 1'b1;
                    end else if (btn_r_pulse) begin
                        if (cx >= max_cx) cx <= 3'd1; else cx <= cx + 1'b1;
                    end
                    else if (btn_u_pulse) begin
                        if (rot[0] == 1'b1) begin
                            if (cy == 3'd0) cy <= 3'd1; else cy <= cy - 1'b1;
                        end else begin
                            if (cy == 3'd0) cy <= 3'd2; else cy <= cy - 1'b1;
                        end
                    end else if (btn_d_pulse) begin
                        if (rot[0] == 1'b1) begin
                            if (cy == 3'd1) cy <= 3'd0; else cy <= cy + 1'b1;
                        end else begin
                            if (cy == 3'd2) cy <= 3'd0; else cy <= cy + 1'b1;
                        end
                    end

                    // Shoot cell
                    if (btn_c_pulse) begin
                        // Check if cell was already shot
                        if (!p1_hits[cx*8 + target_seg] && !p1_misses[cx*8 + target_seg]) begin
                            if (p2_ships[cx*8 + target_seg]) begin
                                // HIT!
                                p1_hits[cx*8 + target_seg] <= 1'b1;
                                if (p2_health == 4'd1) begin
                                    p2_health <= 4'd0;
                                    state     <= STATE_P1_WIN;
                                end else begin
                                    p2_health <= p2_health - 1'b1;
                                    // Player gets another turn on hit!
                                end
                            end else begin
                                // MISS!
                                p1_misses[cx*8 + target_seg] <= 1'b1;
                                state                <= STATE_SWAP_TO_P2;
                                swipe_col            <= 4'd0;
                                delay_timer          <= 8'd0;
                            end
                        end
                    end
                end

                STATE_SWAP_TO_P2: begin
                    if (tick_10hz) begin
                        if (swipe_col >= 4'd8) begin
                            state <= STATE_P2_TURN;
                            cx    <= 3'd4;
                            cy    <= 3'd1;
                        end else begin
                            swipe_col <= swipe_col + 1'b1;
                        end
                    end
                end

                // PLAYER 2 BATTLE ROUND
                STATE_P2_TURN: begin
                    if (rot[0] == 1'b1 && cy == 3'd2) begin
                        cy <= 3'd0;
                    end
                    // Move aiming cursor
                    if (btn_l_pulse) begin
                        if (cx <= 3'd1) cx <= max_cx; else cx <= cx - 1'b1;
                    end else if (btn_r_pulse) begin
                        if (cx >= max_cx) cx <= 3'd1; else cx <= cx + 1'b1;
                    end
                    else if (btn_u_pulse) begin
                        if (rot[0] == 1'b1) begin
                            if (cy == 3'd0) cy <= 3'd1; else cy <= cy - 1'b1;
                        end else begin
                            if (cy == 3'd0) cy <= 3'd2; else cy <= cy - 1'b1;
                        end
                    end else if (btn_d_pulse) begin
                        if (rot[0] == 1'b1) begin
                            if (cy == 3'd1) cy <= 3'd0; else cy <= cy + 1'b1;
                        end else begin
                            if (cy == 3'd2) cy <= 3'd0; else cy <= cy + 1'b1;
                        end
                    end

                    // Shoot cell
                    if (btn_c_pulse) begin
                        // Check if cell was already shot
                        if (!p2_hits[cx*8 + target_seg] && !p2_misses[cx*8 + target_seg]) begin
                            if (p1_ships[cx*8 + target_seg]) begin
                                // HIT!
                                p2_hits[cx*8 + target_seg] <= 1'b1;
                                if (p1_health == 4'd1) begin
                                    p1_health <= 4'd0;
                                    state     <= STATE_P2_WIN;
                                end else begin
                                    p1_health <= p1_health - 1'b1;
                                    // Player gets another turn on hit!
                                end
                            end else begin
                                // MISS!
                                p2_misses[cx*8 + target_seg] <= 1'b1;
                                state                <= STATE_SWAP_TO_P1;
                                swipe_col            <= 4'd0;
                                delay_timer          <= 8'd0;
                            end
                        end
                    end
                end

                STATE_SWAP_TO_P1: begin
                    if (tick_10hz) begin
                        if (swipe_col >= 4'd8) begin
                            state <= STATE_P1_TURN;
                            cx    <= 3'd4;
                            cy    <= 3'd1;
                        end else begin
                            swipe_col <= swipe_col + 1'b1;
                        end
                    end
                end

                // GAME OVER STATES
                STATE_P1_WIN, STATE_P2_WIN: begin
                    if (btn_u_pulse || btn_d_pulse || btn_l_pulse || btn_r_pulse || btn_c_pulse) begin
                        state        <= STATE_BOOT_ANIM;
                        p1_ships     <= 64'h0;
                        p2_ships     <= 64'h0;
                        p1_hits      <= 64'h0;
                        p2_hits      <= 64'h0;
                        p1_misses    <= 64'h0;
                        p2_misses    <= 64'h0;
                        cx           <= 3'd4;
                        cy           <= 3'd1;
                        ship_id      <= 2'd0;
                        p1_health    <= 4'd0;
                        p2_health    <= 4'd0;
                        marquee_idx  <= 5'd0;
                        swipe_col    <= 4'd0;
                    end
                end
                
                default: begin
                    state <= STATE_BOOT_ANIM;
                end
            endcase
        end
    end
endmodule
