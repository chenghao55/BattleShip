## Clock Signal (100MHz on EGo1 is P17)
set_property -dict { PACKAGE_PIN P17    IOSTANDARD LVCMOS33 } [get_ports { clk }];
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports { clk }];

## CPU Reset Button (Active Low, S6 Reset is P15)
set_property -dict { PACKAGE_PIN P15    IOSTANDARD LVCMOS33 } [get_ports { btn_rst_n }];

set_property -dict { PACKAGE_PIN R15    IOSTANDARD LVCMOS33 } [get_ports { btn_c }]; # S2 (Center) -> R15
set_property -dict { PACKAGE_PIN U4     IOSTANDARD LVCMOS33 } [get_ports { btn_u }]; # S4 (Up) -> U4
set_property -dict { PACKAGE_PIN V1     IOSTANDARD LVCMOS33 } [get_ports { btn_l }]; # S3 (Left) -> V1
set_property -dict { PACKAGE_PIN R11    IOSTANDARD LVCMOS33 } [get_ports { btn_r }]; # S0 (Right) -> R11
set_property -dict { PACKAGE_PIN R17    IOSTANDARD LVCMOS33 } [get_ports { btn_d }]; # S1 (Down) -> R17

## LEDs (Active High on EGo1)
set_property -dict { PACKAGE_PIN K2     IOSTANDARD LVCMOS33 } [get_ports { led[0] }];  # LD0
set_property -dict { PACKAGE_PIN J2     IOSTANDARD LVCMOS33 } [get_ports { led[1] }];  # LD1
set_property -dict { PACKAGE_PIN J3     IOSTANDARD LVCMOS33 } [get_ports { led[2] }];  # LD2
set_property -dict { PACKAGE_PIN H4     IOSTANDARD LVCMOS33 } [get_ports { led[3] }];  # LD3
set_property -dict { PACKAGE_PIN J4     IOSTANDARD LVCMOS33 } [get_ports { led[4] }];  # LD4
set_property -dict { PACKAGE_PIN G3     IOSTANDARD LVCMOS33 } [get_ports { led[5] }];  # LD5
set_property -dict { PACKAGE_PIN G4     IOSTANDARD LVCMOS33 } [get_ports { led[6] }];  # LD6
set_property -dict { PACKAGE_PIN F6     IOSTANDARD LVCMOS33 } [get_ports { led[7] }];  # LD7
set_property -dict { PACKAGE_PIN K3     IOSTANDARD LVCMOS33 } [get_ports { led[8] }];  # LD1_0
set_property -dict { PACKAGE_PIN M1     IOSTANDARD LVCMOS33 } [get_ports { led[9] }];  # LD1_1
set_property -dict { PACKAGE_PIN L1     IOSTANDARD LVCMOS33 } [get_ports { led[10] }]; # LD1_2
set_property -dict { PACKAGE_PIN K6     IOSTANDARD LVCMOS33 } [get_ports { led[11] }]; # LD1_3
set_property -dict { PACKAGE_PIN J5     IOSTANDARD LVCMOS33 } [get_ports { led[12] }]; # LD1_4
set_property -dict { PACKAGE_PIN H5     IOSTANDARD LVCMOS33 } [get_ports { led[13] }]; # LD1_5
set_property -dict { PACKAGE_PIN H6     IOSTANDARD LVCMOS33 } [get_ports { led[14] }]; # LD1_6
set_property -dict { PACKAGE_PIN K1     IOSTANDARD LVCMOS33 } [get_ports { led[15] }]; # LD1_7

## Seven-Segment Cathodes (Active High segments on EGo1 common-cathode display)
# Right 4-digit display (seg)
set_property -dict { PACKAGE_PIN D4     IOSTANDARD LVCMOS33 } [get_ports { seg[0] }]; # CA1
set_property -dict { PACKAGE_PIN E3     IOSTANDARD LVCMOS33 } [get_ports { seg[1] }]; # CB1
set_property -dict { PACKAGE_PIN D3     IOSTANDARD LVCMOS33 } [get_ports { seg[2] }]; # CC1
set_property -dict { PACKAGE_PIN F4     IOSTANDARD LVCMOS33 } [get_ports { seg[3] }]; # CD1
set_property -dict { PACKAGE_PIN F3     IOSTANDARD LVCMOS33 } [get_ports { seg[4] }]; # CE1
set_property -dict { PACKAGE_PIN E2     IOSTANDARD LVCMOS33 } [get_ports { seg[5] }]; # CF1
set_property -dict { PACKAGE_PIN D2     IOSTANDARD LVCMOS33 } [get_ports { seg[6] }]; # CG1
set_property -dict { PACKAGE_PIN H2     IOSTANDARD LVCMOS33 } [get_ports { seg[7] }]; # DP1

# Left 4-digit display (seg_left)
set_property -dict { PACKAGE_PIN B4     IOSTANDARD LVCMOS33 } [get_ports { seg_left[0] }]; # CA0
set_property -dict { PACKAGE_PIN A4     IOSTANDARD LVCMOS33 } [get_ports { seg_left[1] }]; # CB0
set_property -dict { PACKAGE_PIN A3     IOSTANDARD LVCMOS33 } [get_ports { seg_left[2] }]; # CC0
set_property -dict { PACKAGE_PIN B1     IOSTANDARD LVCMOS33 } [get_ports { seg_left[3] }]; # CD0
set_property -dict { PACKAGE_PIN A1     IOSTANDARD LVCMOS33 } [get_ports { seg_left[4] }]; # CE0
set_property -dict { PACKAGE_PIN B3     IOSTANDARD LVCMOS33 } [get_ports { seg_left[5] }]; # CF0
set_property -dict { PACKAGE_PIN B2     IOSTANDARD LVCMOS33 } [get_ports { seg_left[6] }]; # CG0
set_property -dict { PACKAGE_PIN D5     IOSTANDARD LVCMOS33 } [get_ports { seg_left[7] }]; # DP0

## Seven-Segment Anodes (Active Low digit enables on EGo1)
set_property -dict { PACKAGE_PIN G2     IOSTANDARD LVCMOS33 } [get_ports { an[0] }]; # AN0
set_property -dict { PACKAGE_PIN C2     IOSTANDARD LVCMOS33 } [get_ports { an[1] }]; # AN1
set_property -dict { PACKAGE_PIN C1     IOSTANDARD LVCMOS33 } [get_ports { an[2] }]; # AN2
set_property -dict { PACKAGE_PIN H1     IOSTANDARD LVCMOS33 } [get_ports { an[3] }]; # AN3
set_property -dict { PACKAGE_PIN G1     IOSTANDARD LVCMOS33 } [get_ports { an[4] }]; # AN4
set_property -dict { PACKAGE_PIN F1     IOSTANDARD LVCMOS33 } [get_ports { an[5] }]; # AN5
set_property -dict { PACKAGE_PIN E1     IOSTANDARD LVCMOS33 } [get_ports { an[6] }]; # AN6
set_property -dict { PACKAGE_PIN G6     IOSTANDARD LVCMOS33 } [get_ports { an[7] }]; # AN7

## Slide Switches (Active High on EGo1)
set_property -dict { PACKAGE_PIN P5     IOSTANDARD LVCMOS33 } [get_ports { sw[0] }]; # SW0
set_property -dict { PACKAGE_PIN P4     IOSTANDARD LVCMOS33 } [get_ports { sw[1] }]; # SW1
set_property -dict { PACKAGE_PIN P3     IOSTANDARD LVCMOS33 } [get_ports { sw[2] }]; # SW2
set_property -dict { PACKAGE_PIN P2     IOSTANDARD LVCMOS33 } [get_ports { sw[3] }]; # SW3
set_property -dict { PACKAGE_PIN R2     IOSTANDARD LVCMOS33 } [get_ports { sw[4] }]; # SW4
set_property -dict { PACKAGE_PIN M4     IOSTANDARD LVCMOS33 } [get_ports { sw[5] }]; # SW5
set_property -dict { PACKAGE_PIN N4     IOSTANDARD LVCMOS33 } [get_ports { sw[6] }]; # SW6
set_property -dict { PACKAGE_PIN R1     IOSTANDARD LVCMOS33 } [get_ports { sw[7] }]; # SW7

## SPI Flash Configuration Settings for Booting
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]
