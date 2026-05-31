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
    reg [1:0] rot;
    reg [1:0] ship_id;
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
    reg p1_placement_valid;
    reg p2_placement_valid;

    always @(*) begin
        p1_placement_valid = 1'b0;
        if (state == STATE_P1_DEPLOY_S1) begin // 2-cell
            if (rot == 2'd0) begin
                if (cx <= 3'd6) begin
                    p1_placement_valid = !p1_ships[cx + cy*8] && !p1_ships[(cx+1) + cy*8];
                end
            end else begin
                if (cy <= 3'd6) begin
                    p1_placement_valid = !p1_ships[cx + cy*8] && !p1_ships[cx + (cy+1)*8];
                end
            end
        end else if (state == STATE_P1_DEPLOY_S2) begin // 3-cell
            if (rot == 2'd0) begin
                if (cx <= 3'd5) begin
                    p1_placement_valid = !p1_ships[cx + cy*8] && 
                                         !p1_ships[(cx+1) + cy*8] && 
                                         !p1_ships[(cx+2) + cy*8];
                end
            end else begin
                if (cy <= 3'd5) begin
                    p1_placement_valid = !p1_ships[cx + cy*8] && 
                                         !p1_ships[cx + (cy+1)*8] && 
                                         !p1_ships[cx + (cy+2)*8];
                end
            end
        end else if (state == STATE_P1_DEPLOY_S3) begin // L-shape
            case (rot)
                2'd0: begin
                    if (cx <= 3'd6 && cy <= 3'd6) begin
                        p1_placement_valid = !p1_ships[cx + cy*8] && 
                                             !p1_ships[(cx+1) + cy*8] && 
                                             !p1_ships[cx + (cy+1)*8];
                    end
                end
                2'd1: begin
                    if (cx >= 3'd1 && cy <= 3'd6) begin
                        p1_placement_valid = !p1_ships[cx + cy*8] && 
                                             !p1_ships[cx + (cy+1)*8] && 
                                             !p1_ships[(cx-1) + cy*8];
                    end
                end
                2'd2: begin
                    if (cx >= 3'd1 && cy >= 3'd1) begin
                        p1_placement_valid = !p1_ships[cx + cy*8] && 
                                             !p1_ships[(cx-1) + cy*8] && 
                                             !p1_ships[cx + (cy-1)*8];
                    end
                end
                2'd3: begin
                    if (cx <= 3'd6 && cy >= 3'd1) begin
                        p1_placement_valid = !p1_ships[cx + cy*8] && 
                                             !p1_ships[cx + (cy-1)*8] && 
                                             !p1_ships[(cx+1) + cy*8];
                    end
                end
            endcase
        end
    end

    always @(*) begin
        p2_placement_valid = 1'b0;
        if (state == STATE_P2_DEPLOY_S1) begin // 2-cell
            if (rot == 2'd0) begin
                if (cx <= 3'd6) begin
                    p2_placement_valid = !p2_ships[cx + cy*8] && !p2_ships[(cx+1) + cy*8];
                end
            end else begin
                if (cy <= 3'd6) begin
                    p2_placement_valid = !p2_ships[cx + cy*8] && !p2_ships[cx + (cy+1)*8];
                end
            end
        end else if (state == STATE_P2_DEPLOY_S2) begin // 3-cell
            if (rot == 2'd0) begin
                if (cx <= 3'd5) begin
                    p2_placement_valid = !p2_ships[cx + cy*8] && 
                                         !p2_ships[(cx+1) + cy*8] && 
                                         !p2_ships[(cx+2) + cy*8];
                end
            end else begin
                if (cy <= 3'd5) begin
                    p2_placement_valid = !p2_ships[cx + cy*8] && 
                                         !p2_ships[cx + (cy+1)*8] && 
                                         !p2_ships[cx + (cy+2)*8];
                end
            end
        end else if (state == STATE_P2_DEPLOY_S3) begin // L-shape
            case (rot)
                2'd0: begin
                    if (cx <= 3'd6 && cy <= 3'd6) begin
                        p2_placement_valid = !p2_ships[cx + cy*8] && 
                                             !p2_ships[(cx+1) + cy*8] && 
                                             !p2_ships[cx + (cy+1)*8];
                    end
                end
                2'd1: begin
                    if (cx >= 3'd1 && cy <= 3'd6) begin
                        p2_placement_valid = !p2_ships[cx + cy*8] && 
                                             !p2_ships[cx + (cy+1)*8] && 
                                             !p2_ships[(cx-1) + cy*8];
                    end
                end
                2'd2: begin
                    if (cx >= 3'd1 && cy >= 3'd1) begin
                        p2_placement_valid = !p2_ships[cx + cy*8] && 
                                             !p2_ships[(cx-1) + cy*8] && 
                                             !p2_ships[cx + (cy-1)*8];
                    end
                end
                2'd3: begin
                    if (cx <= 3'd6 && cy >= 3'd1) begin
                        p2_placement_valid = !p2_ships[cx + cy*8] && 
                                             !p2_ships[cx + (cy-1)*8] && 
                                             !p2_ships[(cx+1) + cy*8];
                    end
                end
            endcase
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
            cx           <= 3'd3;
            cy           <= 3'd3;
            rot          <= 2'd0;
            ship_id      <= 2'd0;
            p1_health    <= 4'd0;
            p2_health    <= 4'd0;
            marquee_idx  <= 5'd0;
            swipe_col    <= 4'd0;
            delay_timer  <= 8'd0;
        end else begin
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
                        cx           <= 3'd3;
                        cy           <= 3'd3;
                        rot          <= 2'd0;
                        ship_id      <= 2'd0;
                        p1_health    <= 4'd0;
                        p2_health    <= 4'd0;
                    end
                end

                // PLAYER 1 DEPLOYMENT STATES
                STATE_P1_DEPLOY_S1, STATE_P1_DEPLOY_S2, STATE_P1_DEPLOY_S3: begin
                    // Navigation & orientation updates
                    if (btn_l_pulse) begin
                        cx  <= cx - 1'b1;
                        rot <= (ship_id == 2'd2) ? 2'd2 : 2'd0;
                    end else if (btn_r_pulse) begin
                        cx  <= cx + 1'b1;
                        rot <= (ship_id == 2'd2) ? 2'd0 : 2'd0;
                    end else if (btn_u_pulse) begin
                        cy  <= cy - 1'b1;
                        rot <= (ship_id == 2'd2) ? 2'd3 : 2'd1;
                    end else if (btn_d_pulse) begin
                        cy  <= cy + 1'b1;
                        rot <= (ship_id == 2'd2) ? 2'd1 : 2'd1;
                    end

                    // Placement action
                    if (btn_c_pulse && p1_placement_valid) begin
                        if (state == STATE_P1_DEPLOY_S1) begin
                            if (rot == 2'd0) begin
                                p1_ships[cx + cy*8] <= 1'b1;
                                p1_ships[(cx+1) + cy*8] <= 1'b1;
                            end else begin
                                p1_ships[cx + cy*8] <= 1'b1;
                                p1_ships[cx + (cy+1)*8] <= 1'b1;
                            end
                            state   <= STATE_P1_DEPLOY_S2;
                            cx      <= 3'd3; cy <= 3'd3; rot <= 2'd0; ship_id <= 2'd1;
                        end else if (state == STATE_P1_DEPLOY_S2) begin
                            if (rot == 2'd0) begin
                                p1_ships[cx + cy*8] <= 1'b1;
                                p1_ships[(cx+1) + cy*8] <= 1'b1;
                                p1_ships[(cx+2) + cy*8] <= 1'b1;
                            end else begin
                                p1_ships[cx + cy*8] <= 1'b1;
                                p1_ships[cx + (cy+1)*8] <= 1'b1;
                                p1_ships[cx + (cy+2)*8] <= 1'b1;
                            end
                            state   <= STATE_P1_DEPLOY_S3;
                            cx      <= 3'd3; cy <= 3'd3; rot <= 2'd0; ship_id <= 2'd2;
                        end else if (state == STATE_P1_DEPLOY_S3) begin
                            case (rot)
                                2'd0: begin
                                    p1_ships[cx + cy*8] <= 1'b1;
                                    p1_ships[(cx+1) + cy*8] <= 1'b1;
                                    p1_ships[cx + (cy+1)*8] <= 1'b1;
                                end
                                2'd1: begin
                                    p1_ships[cx + cy*8] <= 1'b1;
                                    p1_ships[cx + (cy+1)*8] <= 1'b1;
                                    p1_ships[(cx-1) + cy*8] <= 1'b1;
                                end
                                2'd2: begin
                                    p1_ships[cx + cy*8] <= 1'b1;
                                    p1_ships[(cx-1) + cy*8] <= 1'b1;
                                    p1_ships[cx + (cy-1)*8] <= 1'b1;
                                end
                                2'd3: begin
                                    p1_ships[cx + cy*8] <= 1'b1;
                                    p1_ships[cx + (cy-1)*8] <= 1'b1;
                                    p1_ships[(cx+1) + cy*8] <= 1'b1;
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
                            cx      <= 3'd3; cy <= 3'd3; rot <= 2'd0; ship_id <= 2'd0;
                        end else begin
                            delay_timer <= delay_timer + 1'b1;
                        end
                    end
                end

                // PLAYER 2 DEPLOYMENT STATES
                STATE_P2_DEPLOY_S1, STATE_P2_DEPLOY_S2, STATE_P2_DEPLOY_S3: begin
                    // Navigation & orientation updates
                    if (btn_l_pulse) begin
                        cx  <= cx - 1'b1;
                        rot <= (ship_id == 2'd2) ? 2'd2 : 2'd0;
                    end else if (btn_r_pulse) begin
                        cx  <= cx + 1'b1;
                        rot <= (ship_id == 2'd2) ? 2'd0 : 2'd0;
                    end else if (btn_u_pulse) begin
                        cy  <= cy - 1'b1;
                        rot <= (ship_id == 2'd2) ? 2'd3 : 2'd1;
                    end else if (btn_d_pulse) begin
                        cy  <= cy + 1'b1;
                        rot <= (ship_id == 2'd2) ? 2'd1 : 2'd1;
                    end

                    // Placement action
                    if (btn_c_pulse && p2_placement_valid) begin
                        if (state == STATE_P2_DEPLOY_S1) begin
                            if (rot == 2'd0) begin
                                p2_ships[cx + cy*8] <= 1'b1;
                                p2_ships[(cx+1) + cy*8] <= 1'b1;
                            end else begin
                                p2_ships[cx + cy*8] <= 1'b1;
                                p2_ships[cx + (cy+1)*8] <= 1'b1;
                            end
                            state   <= STATE_P2_DEPLOY_S2;
                            cx      <= 3'd3; cy <= 3'd3; rot <= 2'd0; ship_id <= 2'd1;
                        end else if (state == STATE_P2_DEPLOY_S2) begin
                            if (rot == 2'd0) begin
                                p2_ships[cx + cy*8] <= 1'b1;
                                p2_ships[(cx+1) + cy*8] <= 1'b1;
                                p2_ships[(cx+2) + cy*8] <= 1'b1;
                            end else begin
                                p2_ships[cx + cy*8] <= 1'b1;
                                p2_ships[cx + (cy+1)*8] <= 1'b1;
                                p2_ships[cx + (cy+2)*8] <= 1'b1;
                            end
                            state   <= STATE_P2_DEPLOY_S3;
                            cx      <= 3'd3; cy <= 3'd3; rot <= 2'd0; ship_id <= 2'd2;
                        end else if (state == STATE_P2_DEPLOY_S3) begin
                            case (rot)
                                2'd0: begin
                                    p2_ships[cx + cy*8] <= 1'b1;
                                    p2_ships[(cx+1) + cy*8] <= 1'b1;
                                    p2_ships[cx + (cy+1)*8] <= 1'b1;
                                end
                                2'd1: begin
                                    p2_ships[cx + cy*8] <= 1'b1;
                                    p2_ships[cx + (cy+1)*8] <= 1'b1;
                                    p2_ships[(cx-1) + cy*8] <= 1'b1;
                                end
                                2'd2: begin
                                    p2_ships[cx + cy*8] <= 1'b1;
                                    p2_ships[(cx-1) + cy*8] <= 1'b1;
                                    p2_ships[cx + (cy-1)*8] <= 1'b1;
                                end
                                2'd3: begin
                                    p2_ships[cx + cy*8] <= 1'b1;
                                    p2_ships[cx + (cy-1)*8] <= 1'b1;
                                    p2_ships[(cx+1) + cy*8] <= 1'b1;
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
                            cx          <= 3'd3;
                            cy          <= 3'd3;
                            p1_health   <= 4'd8;
                            p2_health   <= 4'd8;
                        end else begin
                            delay_timer <= delay_timer + 1'b1;
                        end
                    end
                end

                // PLAYER 1 BATTLE ROUND
                STATE_P1_TURN: begin
                    // Move aiming cursor
                    if (btn_l_pulse)      cx <= cx - 1'b1;
                    else if (btn_r_pulse) cx <= cx + 1'b1;
                    else if (btn_u_pulse) cy <= cy - 1'b1;
                    else if (btn_d_pulse) cy <= cy + 1'b1;

                    // Shoot cell
                    if (btn_c_pulse) begin
                        // Check if cell was already shot
                        if (!p1_hits[cx + cy*8] && !p1_misses[cx + cy*8]) begin
                            if (p2_ships[cx + cy*8]) begin
                                // HIT!
                                p1_hits[cx + cy*8] <= 1'b1;
                                if (p2_health == 4'd1) begin
                                    p2_health <= 4'd0;
                                    state     <= STATE_P1_WIN;
                                end else begin
                                    p2_health <= p2_health - 1'b1;
                                    // Player gets another turn on hit!
                                end
                            end else begin
                                // MISS!
                                p1_misses[cx + cy*8] <= 1'b1;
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
                            cx    <= 3'd3;
                            cy    <= 3'd3;
                        end else begin
                            swipe_col <= swipe_col + 1'b1;
                        end
                    end
                end

                // PLAYER 2 BATTLE ROUND
                STATE_P2_TURN: begin
                    // Move aiming cursor
                    if (btn_l_pulse)      cx <= cx - 1'b1;
                    else if (btn_r_pulse) cx <= cx + 1'b1;
                    else if (btn_u_pulse) cy <= cy - 1'b1;
                    else if (btn_d_pulse) cy <= cy + 1'b1;

                    // Shoot cell
                    if (btn_c_pulse) begin
                        // Check if cell was already shot
                        if (!p2_hits[cx + cy*8] && !p2_misses[cx + cy*8]) begin
                            if (p1_ships[cx + cy*8]) begin
                                // HIT!
                                p2_hits[cx + cy*8] <= 1'b1;
                                if (p1_health == 4'd1) begin
                                    p1_health <= 4'd0;
                                    state     <= STATE_P2_WIN;
                                end else begin
                                    p1_health <= p1_health - 1'b1;
                                    // Player gets another turn on hit!
                                end
                            end else begin
                                // MISS!
                                p2_misses[cx + cy*8] <= 1'b1;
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
                            cx    <= 3'd3;
                            cy    <= 3'd3;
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
                        cx           <= 3'd3;
                        cy           <= 3'd3;
                        rot          <= 2'd0;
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
