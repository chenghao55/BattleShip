`timescale 1ns / 1ps

module battleship_top #(
    parameter CLK_FREQ = 100_000_000
) (
    input wire clk,
    input wire btn_rst_n,
    input wire btn_u,
    input wire btn_d,
    input wire btn_l,
    input wire btn_r,
    input wire btn_c,
    input wire [7:0] sw,
    output wire [15:0] led,
    output wire [7:0] an,
    output wire [7:0] seg,
    output wire [7:0] seg_left
);
    // Button edge pulses
    wire btn_u_pulse;
    wire btn_d_pulse;
    wire btn_l_pulse;
    wire btn_r_pulse;
    wire btn_c_pulse;

    // Instantiate debouncing rising-edge detectors for the five action buttons
    button_reader #(.CLK_FREQ(CLK_FREQ), .DEBOUNCE_MS(20)) u_reader (
        .clk(clk), .rst_n(btn_rst_n), .btn_in(btn_u), .btn_pressed(btn_u_pulse)
    );
    button_reader #(.CLK_FREQ(CLK_FREQ), .DEBOUNCE_MS(20)) d_reader (
        .clk(clk), .rst_n(btn_rst_n), .btn_in(btn_d), .btn_pressed(btn_d_pulse)
    );
    button_reader #(.CLK_FREQ(CLK_FREQ), .DEBOUNCE_MS(20)) l_reader (
        .clk(clk), .rst_n(btn_rst_n), .btn_in(btn_l), .btn_pressed(btn_l_pulse)
    );
    button_reader #(.CLK_FREQ(CLK_FREQ), .DEBOUNCE_MS(20)) r_reader (
        .clk(clk), .rst_n(btn_rst_n), .btn_in(btn_r), .btn_pressed(btn_r_pulse)
    );
    button_reader #(.CLK_FREQ(CLK_FREQ), .DEBOUNCE_MS(20)) c_reader (
        .clk(clk), .rst_n(btn_rst_n), .btn_in(btn_c), .btn_pressed(btn_c_pulse)
    );

    // Timing and blinking ticks
    wire tick_1khz;
    wire tick_10hz;
    wire tick_1hz;
    wire blink_fast;
    wire blink_slow;

    clk_div #(.CLK_FREQ(CLK_FREQ)) div_inst (
        .clk(clk),
        .rst_n(btn_rst_n),
        .tick_1khz(tick_1khz),
        .tick_10hz(tick_10hz),
        .tick_1hz(tick_1hz),
        .blink_fast(blink_fast),
        .blink_slow(blink_slow)
    );

    // State, board and health variables
    wire [3:0] state;
    wire [63:0] p1_ships;
    wire [63:0] p2_ships;
    wire [63:0] p1_hits;
    wire [63:0] p2_hits;
    wire [63:0] p1_misses;
    wire [63:0] p2_misses;
    wire [2:0] cx;
    wire [2:0] cy;
    wire [1:0] ship_id;
    wire [1:0] rot;
    wire [3:0] p1_health;
    wire [3:0] p2_health;
    wire [4:0] marquee_idx;
    wire [3:0] swipe_col;

    // Instantiate game engine
    game_engine engine_inst (
        .clk(clk),
        .rst_n(btn_rst_n),
        .btn_u_pulse(btn_u_pulse),
        .btn_d_pulse(btn_d_pulse),
        .btn_l_pulse(btn_l_pulse),
        .btn_r_pulse(btn_r_pulse),
        .btn_c_pulse(btn_c_pulse),
        .sw_rot(sw[1:0]),
        .tick_10hz(tick_10hz),
        .tick_1hz(tick_1hz),
        .state_out(state),
        .p1_ships_flat(p1_ships),
        .p2_ships_flat(p2_ships),
        .p1_hits_flat(p1_hits),
        .p2_hits_flat(p2_hits),
        .p1_misses_flat(p1_misses),
        .p2_misses_flat(p2_misses),
        .cx_out(cx),
        .cy_out(cy),
        .ship_id_out(ship_id),
        .rot_out(rot),
        .p1_health_out(p1_health),
        .p2_health_out(p2_health),
        .marquee_idx_out(marquee_idx),
        .swipe_col_out(swipe_col)
    );

    // Generate output matrix from grid and animation states
    wire [63:0] matrix_data;

    disp_mux mux_inst (
        .state(state),
        .blink_fast(blink_fast),
        .blink_slow(blink_slow),
        .p1_ships(p1_ships),
        .p2_ships(p2_ships),
        .p1_hits(p1_hits),
        .p2_hits(p2_hits),
        .p1_misses(p1_misses),
        .p2_misses(p2_misses),
        .cx(cx),
        .cy(cy),
        .ship_id(ship_id),
        .rot(rot),
        .marquee_idx(marquee_idx),
        .swipe_col(swipe_col),
        .matrix_out(matrix_data)
    );

    // Scan matrix onto the eight physical seven-segment digits
    seven_seg_displayer displayer_inst (
        .clk(clk),
        .rst_n(btn_rst_n),
        .tick_1khz(tick_1khz),
        .matrix_in(matrix_data),
        .an(an),
        .seg(seg),
        .seg_left(seg_left)
    );

    // Convert player health metrics to physical LED bargraph indicators
    led_displayer led_displayer_inst (
        .p1_health(p1_health),
        .p2_health(p2_health),
        .led(led)
    );
endmodule
