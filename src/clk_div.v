`timescale 1ns / 1ps

module clk_div #(
    parameter CLK_FREQ = 100_000_000
) (
    input wire clk,
    input wire rst_n,
    output reg tick_1khz,
    output reg tick_10hz,
    output reg tick_1hz,
    output reg blink_fast, // 4 Hz square wave
    output reg blink_slow  // 1 Hz square wave
);
    reg [16:0] cnt_1khz;
    reg [23:0] cnt_10hz;
    reg [26:0] cnt_1hz;
    reg [23:0] cnt_blink_fast;
    reg [25:0] cnt_blink_slow;
    
    // Limits based on target clock frequency
    localparam CNT_1KHZ_MAX = CLK_FREQ / 1000;
    localparam CNT_10HZ_MAX = CLK_FREQ / 10;
    localparam CNT_1HZ_MAX  = CLK_FREQ;
    localparam CNT_FAST_MAX = CLK_FREQ / 8; // 8 Hz toggle -> 4 Hz square wave
    localparam CNT_SLOW_MAX = CLK_FREQ / 2; // 2 Hz toggle -> 1 Hz square wave

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt_1khz <= 0;
            tick_1khz <= 1'b0;
        end else begin
            if (cnt_1khz >= CNT_1KHZ_MAX - 1) begin
                cnt_1khz <= 0;
                tick_1khz <= 1'b1;
            end else begin
                cnt_1khz <= cnt_1khz + 1;
                tick_1khz <= 1'b0;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt_10hz <= 0;
            tick_10hz <= 1'b0;
        end else begin
            if (cnt_10hz >= CNT_10HZ_MAX - 1) begin
                cnt_10hz <= 0;
                tick_10hz <= 1'b1;
            end else begin
                cnt_10hz <= cnt_10hz + 1;
                tick_10hz <= 1'b0;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt_1hz <= 0;
            tick_1hz <= 1'b0;
        end else begin
            if (cnt_1hz >= CNT_1HZ_MAX - 1) begin
                cnt_1hz <= 0;
                tick_1hz <= 1'b1;
            end else begin
                cnt_1hz <= cnt_1hz + 1;
                tick_1hz <= 1'b0;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt_blink_fast <= 0;
            blink_fast <= 1'b0;
        end else begin
            if (cnt_blink_fast >= CNT_FAST_MAX - 1) begin
                cnt_blink_fast <= 0;
                blink_fast <= ~blink_fast;
            end else begin
                cnt_blink_fast <= cnt_blink_fast + 1;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt_blink_slow <= 0;
            blink_slow <= 1'b0;
        end else begin
            if (cnt_blink_slow >= CNT_SLOW_MAX - 1) begin
                cnt_blink_slow <= 0;
                blink_slow <= ~blink_slow;
            end else begin
                cnt_blink_slow <= cnt_blink_slow + 1;
            end
        end
    end
endmodule
