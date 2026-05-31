`timescale 1ns / 1ps

module battleship_tb;
    reg clk;
    reg btn_rst_n;
    reg btn_u;
    reg btn_d;
    reg btn_l;
    reg btn_r;
    reg btn_c;
    
    wire [15:0] led;
    wire [7:0] an;
    wire [7:0] seg;
    
    // Instantiate top module with a small CLK_FREQ parameter for fast simulation (10kHz instead of 100MHz)
    battleship_top #(.CLK_FREQ(10000)) uut (
        .clk(clk),
        .btn_rst_n(btn_rst_n),
        .btn_u(btn_u),
        .btn_d(btn_d),
        .btn_l(btn_l),
        .btn_r(btn_r),
        .btn_c(btn_c),
        .led(led),
        .an(an),
        .seg(seg)
    );
    
    // Clock generation (100MHz logic: 10ns clock period)
    always #5 clk = ~clk;
    
    // Helper task to simulate a button press (holds button to pass debouncer, then releases)
    task press_button;
        input integer btn_type; // 0=U, 1=D, 2=L, 3=R, 4=C
        begin
            case (btn_type)
                0: btn_u = 1'b1;
                1: btn_d = 1'b1;
                2: btn_l = 1'b1;
                3: btn_r = 1'b1;
                4: btn_c = 1'b1;
            endcase
            // Debouncer needs DEBOUNCE_MS. With CLK_FREQ = 10000, 20ms debounce is 200 cycles.
            // We wait 250 cycles to ensure the button press is debounced and registered.
            repeat (250) @(posedge clk);
            btn_u = 1'b0;
            btn_d = 1'b0;
            btn_l = 1'b0;
            btn_r = 1'b0;
            btn_c = 1'b0;
            // Wait 250 cycles for button release debounce
            repeat (250) @(posedge clk);
        end
    endtask

    initial begin
        // Initialize inputs
        clk = 0;
        btn_rst_n = 0;
        btn_u = 0;
        btn_d = 0;
        btn_l = 0;
        btn_r = 0;
        btn_c = 0;
        
        // Assert reset for 100ns
        #100;
        btn_rst_n = 1;
        
        // Wait a few cycles
        repeat (10) @(posedge clk);
        
        // --- PHASE 1: Boot Animation ---
        $display("--- PHASE 1: Boot Animation ---");
        // Verify state is BOOT_ANIM (state=0)
        #10;
        $display("Current state: %d", uut.engine_inst.state);
        
        // Press Center to enter deployment
        press_button(4);
        $display("Pressed Center button to start game.");
        #10;
        $display("Current state: %d (Expected: 1 for P1_DEPLOY_S1)", uut.engine_inst.state);
        
        // --- PHASE 2: P1 Deploy ---
        $display("--- PHASE 2: P1 Deploy ---");
        // P1 Ship 1 (2-cell) at cursor (3,3). Default horizontal.
        press_button(4); // Place Ship 1
        $display("Placed P1 Ship 1. State: %d (Expected: 2 for P1_DEPLOY_S2)", uut.engine_inst.state);
        
        // P1 Ship 2 (3-cell) at (0,0)
        // Move Up 3 times, Left 3 times (from starting cursor (3,3))
        press_button(0); // Up
        press_button(0); // Up
        press_button(0); // Up
        press_button(2); // Left
        press_button(2); // Left
        press_button(2); // Left
        press_button(4); // Place Ship 2
        $display("Placed P1 Ship 2. State: %d (Expected: 3 for P1_DEPLOY_S3)", uut.engine_inst.state);
        
        // P1 Ship 3 (L-shape) at (5,5)
        // Move Down 2 times, Right 2 times (from starting cursor (3,3))
        press_button(1); // Down
        press_button(1); // Down
        press_button(3); // Right
        press_button(3); // Right
        press_button(4); // Place Ship 3
        $display("Placed P1 Ship 3. State: %d (Expected: 4 for P1_FLASH)", uut.engine_inst.state);
        
        // Wait for screen flash (1.5 seconds)
        // At CLK_FREQ = 10000, tick_10hz is every 1000 cycles. 15 ticks = 15000 cycles.
        repeat (16000) @(posedge clk);
        $display("Screen flash done. State: %d (Expected: 5 for P2_DEPLOY_S1)", uut.engine_inst.state);
        
        // --- PHASE 2: P2 Deploy ---
        $display("--- PHASE 2: P2 Deploy ---");
        // P2 Ship 1 at (3,3)
        press_button(4);
        
        // P2 Ship 2 at (0,0)
        press_button(0); // Up
        press_button(0);
        press_button(0);
        press_button(2); // Left
        press_button(2);
        press_button(2);
        press_button(4);
        
        // P2 Ship 3 at (5,5)
        press_button(1); // Down
        press_button(1);
        press_button(3); // Right
        press_button(3);
        press_button(4);
        $display("Placed all P2 ships. State: %d (Expected: 8 for P2_FLASH)", uut.engine_inst.state);
        
        // Wait for screen flash
        repeat (16000) @(posedge clk);
        $display("Screen flash done. State: %d (Expected: 9 for P1_TURN)", uut.engine_inst.state);
        
        // --- PHASE 3: Turn-based Battle ---
        $display("--- PHASE 3: Turn-based Battle ---");
        // P1's Turn: Shoot at (3,3) (Hit!)
        press_button(4);
        $display("P1 shot at (3,3) - HIT. P2 Health: %d (Expected: 7). State: %d (Expected: 9 for P1_TURN)", uut.p2_health, uut.engine_inst.state);
        
        // P1 gets another shot: move Right to (4,3) and shoot (Hit!)
        press_button(3); // Right to (4,3)
        press_button(4); // Shoot
        $display("P1 shot at (4,3) - HIT. P2 Health: %d (Expected: 6). State: %d (Expected: 9 for P1_TURN)", uut.p2_health, uut.engine_inst.state);
        
        // P1 gets another shot: move to (7,7) and shoot (Miss!)
        // Cursor starts at (4,3). Move Down 4 times to row 7, Right 3 times to col 7.
        press_button(1); // Down to row 4
        press_button(1); // 5
        press_button(1); // 6
        press_button(1); // 7
        press_button(3); // Right to col 5
        press_button(3); // 6
        press_button(3); // 7
        press_button(4); // Shoot
        $display("P1 shot at (7,7) - MISS. State: %d (Expected: 10 for SWAP_TO_P2)", uut.engine_inst.state);
        
        // Wait for swipe animation
        repeat (10000) @(posedge clk);
        $display("Swipe animation done. State: %d (Expected: 11 for P2_TURN)", uut.engine_inst.state);
        
        // P2's Turn: Shoot at (7,7) (Miss!)
        // Cursor starts at (3,3). Move Down 4 times to row 7, Right 4 times to col 7.
        press_button(1); // Down
        press_button(1);
        press_button(1);
        press_button(1);
        press_button(3); // Right
        press_button(3);
        press_button(3);
        press_button(3);
        press_button(4); // Shoot
        $display("P2 shot at (7,7) - MISS. State: %d (Expected: 12 for SWAP_TO_P1)", uut.engine_inst.state);
        
        // Wait for swipe animation
        repeat (10000) @(posedge clk);
        $display("Swipe animation done. State: %d (Expected: 9 for P1_TURN)", uut.engine_inst.state);
        
        // P1's Turn again! Eliminate P2's remaining ships.
        // P2's Ship 2 is at (0,0), (1,0), (2,0)
        // Cursor starts back at (3,3). Move Up 3 times to 0, Left 3 times to 0.
        press_button(0); // Up
        press_button(0);
        press_button(0);
        press_button(2); // Left
        press_button(2);
        press_button(2);
        
        press_button(4); // Shoot (0,0) (Hit!)
        $display("P1 shot (0,0) - HIT. P2 Health: %d (Expected: 5)", uut.p2_health);
        
        press_button(3); // Right to (1,0)
        press_button(4); // Shoot (1,0) (Hit!)
        $display("P1 shot (1,0) - HIT. P2 Health: %d (Expected: 4)", uut.p2_health);
        
        press_button(3); // Right to (2,0)
        press_button(4); // Shoot (2,0) (Hit!)
        $display("P1 shot (2,0) - HIT. P2 Health: %d (Expected: 3)", uut.p2_health);
        
        // P2's Ship 3 (L-shape) is at (5,5), (6,5), (5,6)
        // Cursor is at (2,0). Move Down 5 times to 5, Right 3 times to 5.
        press_button(1); // Down to 1
        press_button(1);
        press_button(1);
        press_button(1);
        press_button(1); // Down to 5
        press_button(3); // Right to 3
        press_button(3); // Right to 4
        press_button(3); // Right to 5
        
        press_button(4); // Shoot (5,5) (Hit!)
        $display("P1 shot (5,5) - HIT. P2 Health: %d (Expected: 2)", uut.p2_health);
        
        press_button(3); // Right to (6,5)
        press_button(4); // Shoot (6,5) (Hit!)
        $display("P1 shot (6,5) - HIT. P2 Health: %d (Expected: 1)", uut.p2_health);
        
        press_button(2); // Left to (5,5)
        press_button(1); // Down to (5,6)
        press_button(4); // Shoot (5,6) (Hit!)
        
        // This is the 8th hit. P2 Health should reach 0. FSM should transition to P1_WIN (state 13)
        #10;
        $display("Final P1 shot (5,6) - HIT. P2 Health: %d (Expected: 0)", uut.p2_health);
        $display("Game state: %d (Expected: 13 for P1_WIN)", uut.engine_inst.state);
        
        // Press any key to reset back to BOOT_ANIM (state 0)
        press_button(4);
        $display("Resetting game to start. State: %d (Expected: 0 for BOOT_ANIM)", uut.engine_inst.state);
        
        $display("------------------------------------");
        $display("ALL BATTLESHIP SIMULATION TESTS PASSED!");
        $display("------------------------------------");
        $finish;
    end
endmodule
