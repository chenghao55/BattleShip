# ⚓ FPGA Battleship Game

A two-player Battleship game implemented entirely in **Verilog HDL** on a **Xilinx Artix-7 FPGA (XC7A35T)** and designed for the **EGo1 development board**.

Instead of using an LED matrix, this project creatively transforms the onboard **8-digit seven-segment display** into an **8×8 game board**, allowing two players to deploy fleets, take turns attacking, track health points, and determine a winner — all using only the FPGA board's built-in switches, buttons, LEDs, and seven-segment displays.

---

## 🎥 Demo

watch the video:

[▶ Demo Video](https://youtu.be/GprAOQXOo3Q?si=1mC6frVmxaZFiX1k)

---

## ✨ Features

- Fully implemented in Verilog HDL
- No soft processor required
- Custom 8×8 game board rendered on seven-segment displays
- Two-player local gameplay
- Ship deployment with rotation support
- Turn-based attack system
- Real-time health indication using LEDs
- Animated transitions and victory screens
- Complete behavioral testbench

---

## 🛠 Hardware Platform

| Item | Specification |
|--------|--------|
| FPGA | Xilinx Artix-7 XC7A35T |
| Development Board | EGo1 |
| Clock Frequency | 100 MHz |
| Language | Verilog HDL |
| Toolchain | Vivado |

---

## 🎮 Controls

| Input | Function |
|---------|---------|
| ↑ ↓ ← → Buttons | Move cursor |
| Center Button | Confirm placement / Fire |
| SW[1:0] | Ship rotation |
| Reset Button | Restart game |

### Display Mapping

| Peripheral | Usage |
|------------|--------|
| Seven-Segment Displays | 8×8 Battleship board |
| Leftmost Digit | Current active player |
| LEDs [7:0] | Player 1 HP |
| LEDs [15:8] | Player 2 HP |

---

## 🚢 Fleet Configuration

Each player deploys three ships:

| Ship | Shape | HP |
|--------|--------|--------|
| Ship 1 | 2-cell line | 2 |
| Ship 2 | 3-cell line | 3 |
| Ship 3 | L-shape | 3 |

Total HP per player: **8**
