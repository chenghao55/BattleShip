`timescale 1ns / 1ps

module button_reader #(
    parameter CLK_FREQ = 100_000_000,
    parameter DEBOUNCE_MS = 20
) (
    input wire clk,
    input wire rst_n,
    input wire btn_in,
    output reg btn_pressed
);
    // Determine the number of clock cycles for the debounce period
    localparam integer DIVIDER_MAX = CLK_FREQ / 1000 * DEBOUNCE_MS;
    
    reg [$clog2(DIVIDER_MAX)-1:0] timer;
    reg btn_sync_0;
    reg btn_sync_1;
    reg btn_state;
    
    // Synchronize button input to mitigate metastability
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            btn_sync_0 <= 1'b0;
            btn_sync_1 <= 1'b0;
        end else begin
            btn_sync_0 <= btn_in;
            btn_sync_1 <= btn_sync_0;
        end
    end
    
    // Debouncing counter and rising edge detection
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            timer <= 0;
            btn_state <= 1'b0;
            btn_pressed <= 1'b0;
        end else begin
            btn_pressed <= 1'b0;
            if (btn_sync_1 != btn_state) begin
                if (timer >= DIVIDER_MAX - 1) begin
                    timer <= 0;
                    btn_state <= btn_sync_1;
                    if (btn_sync_1 && !btn_state) begin
                        btn_pressed <= 1'b1;
                    end
                end else begin
                    timer <= timer + 1;
                end
            end else begin
                timer <= 0;
            end
        end
    end
endmodule
