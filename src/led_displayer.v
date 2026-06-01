`timescale 1ns / 1ps

module led_displayer (
    input wire [3:0] p1_health,
    input wire [3:0] p2_health,
    output wire [15:0] led
);
    // Function to convert health value 0-8 to an 8-bit thermometer code bar graph
    function [7:0] health_to_bar;
        input [3:0] health;
        begin
            case (health)
                4'd1: health_to_bar = 8'b00000001;
                4'd2: health_to_bar = 8'b00000011;
                4'd3: health_to_bar = 8'b00000111;
                4'd4: health_to_bar = 8'b00001111;
                4'd5: health_to_bar = 8'b00011111;
                4'd6: health_to_bar = 8'b00111111;
                4'd7: health_to_bar = 8'b01111111;
                4'd8: health_to_bar = 8'b11111111;
                default: health_to_bar = 8'b00000000;
            endcase
        end
    endfunction

    // Assign left 8 LEDs to P2 and right 8 LEDs to P1
    assign led[15:8] = health_to_bar(p2_health);
    assign led[7:0]  = health_to_bar(p1_health);
endmodule
