# Game Logic
```mermaid
graph TD
    %% 階段一：開始
    subgraph Phase1 [階段一：遊戲初始化]
        Start([開機 / Reset]) --> BootAnim[7段顯示器開機動畫 / 跑馬燈]
        BootAnim --> WaitInput{是否有任何按鈕按下?}
        WaitInput -- No --> BootAnim
    end

    %% 階段二：放置船艦
    subgraph Phase2 [階段二：佈署船艦]
        WaitInput -- Yes --> P1_Deploy[玩家一 佈署船艦]
        P1_Deploy --> P1_Move{上下左右?}
        P1_Move -- 移動 --> P1_Grid[棋盤 LED 閃爍游標移動]
        P1_Grid --> P1_Move
        P1_Move -- 中心按鈕 --> P1_Place[放置 1格*4/直2格 橫2格 船艦]
        P1_Place --> P1_Check{3台船皆佈署完畢?}
        P1_Check -- No --> P1_Move
        
        P1_Check -- Yes --> Screen_Flash[螢幕全亮特效 攻守交換]
        
        Screen_Flash --> P2_Deploy[玩家二 佈署船艦]
        P2_Deploy --> P2_Move{上下左右?}
        P2_Move -- 移動 --> P2_Grid[棋盤 LED 閃爍游標移動]
        P2_Grid --> P2_Move
        P2_Move -- 中心按鈕 --> P2_Place[放置 1格/2格/L型 船艦]
        P2_Check2{3台船皆佈署完畢?}
        P2_Place --> P2_Check2
        P2_Check2 -- No --> P2_Move
    end

    %% 階段三：攻守輪流
    subgraph Phase3 [階段三：回合戰鬥]
        P2_Check2 -- Yes --> Turn_Init[初始化雙方剩餘 LED 燈: 左8 右8]
        Turn_Init --> P1_Turn[輪到 玩家一 攻擊]
        
        P1_Turn --> P1_Aim{上下左右移動瞄準}
        P1_Aim -- 中心按鈕投放 --> P1_Attack{是否擊中 P2 船艦?}
        
        P1_Attack -- Yes_擊中 --> P1_Hit[該格 LED 長亮 / P2 剩餘 LED 減 1]
        P1_Hit --> P2_Alive{P2 還有剩餘船隻?}
        P2_Alive -- Yes --> P1_Turn
        
        P1_Attack -- No_落空 --> Swap_Effect[攻守交換特效: 全亮後由左至右更新]
        
        Swap_Effect --> P2_Turn[輪到 玩家二 攻擊]
        P2_Turn --> P2_Aim{上下左右移動瞄準}
        P2_Aim -- 中心按鈕投放 --> P2_Attack{是否擊中 P1 船艦?}
        
        P2_Attack -- Yes_擊中 --> P2_Hit[該格 LED 長亮 / P1 剩餘 LED 減 1]
        P2_Hit --> P1_Alive{P1 還有剩餘船隻?}
        P1_Alive -- Yes --> P2_Turn
        
        P2_Attack -- No_落空 --> Swap_Effect2[攻守交換特效: 全亮後由左至右更新]
        Swap_Effect2 --> P1_Turn
    end

    %% 階段四：遊戲結算
    subgraph Phase4 [階段四：遊戲結算]
        P2_Alive -- No_P2全滅 --> P1_Win[玩家一獲勝]
        P1_Win --> P1_Show[7段顯示器: - - - - L 0 5 E<br>右側 LED 全滅]
        
        P1_Alive -- No_P1全滅 --> P2_Win[玩家二獲勝]
        P2_Win --> P2_Show[7段顯示器: L 0 5 E - - - -<br>左側 LED 全滅]
        
        P1_Show --> GameOver{按下任意鍵 / 長按中心鍵?}
        P2_Show --> GameOver
        GameOver -- Yes --> Start
    end

    %% 樣式調整
    style Start fill:#f9f,stroke:#333,stroke-width:2px
    style Screen_Flash fill:#ff9,stroke:#333,stroke-width:1px
    style Swap_Effect fill:#ff9,stroke:#333,stroke-width:1px
    style Swap_Effect2 fill:#ff9,stroke:#333,stroke-width:1px
```
# ⚓ FPGA 戰艦棋遊戲：硬體模組詳細設計規格書 (Module Specifications)

本文件詳細列出 FPGA 戰艦棋遊戲專案中各硬體模組的 **輸入/輸出介面 (I/O)**、**演算法邏輯 (Logic Algorithm)**、以及 **資料儲存暫存器 (Data Storage)**。

---

## 📌 系統模組架構圖 (Dataflow Overview)
```mermaid
graph TD
    %% 外部輸入
    BTNS[btn_u, btn_d, btn_l, btn_r, btn_c] -->|實體輸入| TopModule[battleship_top]
    SW[sw_rot] -->|指撥開關| TopModule
    CLK_100M[clk] -->|100MHz 晶振| TopModule
    
    subgraph battleship_top [Top Module 內部連線]
        %% 子模組
        TopModule -->|btn_in| Debounce[button_reader x5]
        TopModule -->|clk_100M| ClkDiv[clk_div]
        TopModule -->|clk_100M| SegDisplayer[seven_seg_displayer]
        
        Debounce -->|btn_pressed pulses| Engine[game_engine]
        ClkDiv -->|ticks & blinks| Engine
        ClkDiv -->|blink_fast/slow| DispMux[disp_mux]
        
        Engine -->|state, cx, cy, ship_id, rot, marquee, swipe| DispMux
        Engine -->|p1/p2 ships, hits, misses| DispMux
        Engine -->|p1/p2 health| LedDisplayer[led_displayer]
        
        DispMux -->|matrix_out 64-bit| SegDisplayer
    end
    
    %% 外部輸出
    SegDisplayer -->|an, seg, seg_left| PhysicalSegs[8位數七段顯示器]
    LedDisplayer -->|led 16-bit| PhysicalLEDs[16顆實體 LED]
```

---

## 1. 頂層連接模組：`battleship_top`
*   **主要功能**：負責定義晶片與外部實體引腳的連接關係（Pin Constraints），並將系統的各個子模組（消抖、時脈分頻、遊戲主引擎、顯示多工器、數碼管與 LED 驅動器）進行實例化（Instantiation）與網線連接。

### 📥 輸出/輸入介面 (I/O)
| 埠口名稱 | 方向 | 寬度 | 功能說明 |
| :--- | :--- | :--- | :--- |
| `clk` | Input | 1-bit | EGo1 開發板上的 100 MHz 系統主時脈源 |
| `btn_rst_n` | Input | 1-bit | 系統重設按鈕（主機 CPU 復位，低電平有效） |
| `btn_u`, `btn_d`, `btn_l`, `btn_r`, `btn_c` | Input | 1-bit | 上、下、左、右、確認中心實體按鍵輸入 |
| `sw` | Input | 8-bit | 指撥開關輸入（使用 `sw[1:0]` 進行部署時的旋轉選擇） |
| `led` | Output | 16-bit | 16顆實體發光二極體（顯示 P1/P2 剩餘血量） |
| `an` | Output | 8-bit | 8個七段顯示器的共陰極控制訊號（低電平有效） |
| `seg` | Output | 8-bit | 右側 4 個顯示器的段控制訊號（a-g, dp，高電平有效） |
| `seg_left` | Output | 8-bit | 左側 4 個顯示器的段控制訊號（a-g, dp，高電平有效） |

### 💾 資料儲存 (Data Storage)
*   **無內部暫存器**（純組合電路與子模組的連線線網 `wire`）。

### ⚙️ 演算法與控制邏輯
*   **按鈕預處理**：例化 5 個 `button_reader` 模組，將實體按鈕雜訊消抖，輸出單時脈週期的脈衝（Pulse）。
*   **時脈分頻**：例化 `clk_div` 生成 1kHz、10Hz、1Hz 定時器，以及游標快閃、落空點慢閃控制訊號。
*   **遊戲邏輯更新**：例化 `game_engine`，依據按鈕脈衝更新遊戲主狀態機與棋盤暫存器。
*   **顯示與解碼**：將 `game_engine` 的扁平化矩陣數據送入 `disp_mux` 編碼出 64-bit 像素資料，再由 `seven_seg_displayer` 以消隱動態掃描輸出到數碼管；同時將雙方血量送入 `led_displayer` 控制 LED。

---

## 2. 按鈕去彈跳與邊緣偵測：`button_reader`
*   **主要功能**：消除機械按鈕在按下與放開瞬間產生的彈跳雜訊（Debounce），並擷取按鍵被按下的「上升沿」，在輸出端產生一個時脈週期的脈衝訊號。

### 📥 輸出/輸入介面 (I/O)
| 埠口名稱 | 方向 | 寬度 | 功能說明 |
| :--- | :--- | :--- | :--- |
| `clk` | Input | 1-bit | 100 MHz 系統主時脈 |
| `rst_n` | Input | 1-bit | 系統重設訊號（低電平有效） |
| `btn_in` | Input | 1-bit | 實體非同步按鈕輸入 |
| `btn_pressed` | Output | 1-bit | 去彈跳後，偵測到按鈕按下的單時脈週期高電平脈衝 |

### 💾 資料儲存 (Data Storage)
*   `btn_sync_0`, `btn_sync_1` (各 1-bit)：二級暫存器鏈，將異步按鈕訊號與 100MHz 系統主時脈同步，**消除亞穩態 (Metastability)**。
*   `btn_state` (1-bit)：鎖存當前穩定的按鍵狀態（`0` 為放開，`1` 為按下）。
*   `timer` (寬度由 `$clog2(DIVIDER_MAX)` 決定)：時間計數器，用於計算消抖時間（設為 20ms）。

### ⚙️ 演算法與控制邏輯
1.  **非同步同步化**：`btn_sync_0 <= btn_in; btn_sync_1 <= btn_sync_0;`。
2.  **去彈跳計數**：
    *   若輸入的同步狀態 `btn_sync_1` 與當前穩定的狀態 `btn_state` 不同，代表電平正在彈跳或切換，計數器 `timer` 開始累加。
    *   若計數器計滿（`timer == DIVIDER_MAX - 1`，即達 20ms），且電平依然不同，說明按鍵狀態已穩定切換，更新穩定電平：`btn_state <= btn_sync_1;`，並將 `timer` 歸零。
    *   若過程中兩者恢復一致，表示之前只是短暫的機械雜訊，`timer` 立即歸零。
3.  **邊緣檢測**：若檢測到正向邊緣（`btn_sync_1 == 1` 且 `btn_state == 0`，代表剛剛按下），輸出一個時脈週期的脈衝 `btn_pressed <= 1'b1;`。

---

## 3. 時脈分頻器：`clk_div`
*   **主要功能**：將 100MHz 的高頻系統主時脈進行除頻，衍生出遊戲引擎各模組所需的低頻 Tick 脈衝及呼吸/閃爍方波。

### 📥 輸出/輸入介面 (I/O)
| 埠口名稱 | 方向 | 寬度 | 功能說明 |
| :--- | :--- | :--- | :--- |
| `clk` | Input | 1-bit | 100 MHz 系統主時脈 |
| `rst_n` | Input | 1-bit | 重設訊號（低電平有效） |
| `tick_1khz` | Output | 1-bit | 1 kHz 單週期脈衝 (每 1ms 高電平一次) |
| `tick_10hz` | Output | 1-bit | 10 Hz 單週期脈衝 (每 100ms 高電平一次，主要動畫/延時時脈) |
| `tick_1hz` | Output | 1-bit | 1 Hz 單週期脈衝 (每 1s 高電平一次) |
| `blink_fast` | Output | 1-bit | 4 Hz 占空比 50% 方波 (每 125ms 翻轉一次，用於快閃游標) |
| `blink_slow` | Output | 1-bit | 1 Hz 占空比 50% 方波 (每 500ms 翻轉一次，用於落空點慢閃) |

### 💾 資料儲存 (Data Storage)
*   `cnt_1khz` (17-bit), `cnt_10hz` (24-bit), `cnt_1hz` (27-bit)：各計數器，用於計算主時脈週期數以產生 Tick 脈衝。
*   `cnt_blink_fast` (24-bit), `cnt_blink_slow` (26-bit)：用於產生占空比 50% 的閃爍方波。

### ⚙️ 演算法與控制邏輯
*   **脈衝產生邏輯 (Tick)**：以 10Hz 為例，計數器 `cnt_10hz` 每當達到上限 `CLK_FREQ / 10 - 1` 時，輸出 `tick_10hz <= 1'b1` 且計數器歸零，其餘時間 `tick_10hz <= 1'b0`。
*   **閃爍方波邏輯 (Blink)**：以 4Hz 快閃為例，計數器 `cnt_blink_fast` 達到上限 `CLK_FREQ / 8 - 1` 時，將輸出狀態取反 `blink_fast <= ~blink_fast`，並將計數器歸零。

---

## 4. 遊戲核心控制引擎：`game_engine`
*   **主要功能**：控制整個遊戲的有限狀態機（FSM），維護雙方棋盤船隻、擊中點、落空點的暫存狀態，處理玩家移動游標、旋轉船隻、射擊判定、血量結算等核心邏輯。

### 📥 輸出/輸入介面 (I/O)
| 埠口名稱 | 方向 | 寬度 | 功能說明 |
| :--- | :--- | :--- | :--- |
| `clk`, `rst_n` | Input | 1-bit | 時脈與重設 |
| `btn_u_pulse`, `btn_d_pulse` | Input | 1-bit | 上、下按鈕邊緣脈衝（垂直移游標） |
| `btn_l_pulse`, `btn_r_pulse` | Input | 1-bit | 左、右按鈕邊緣脈衝（水平移游標） |
| `btn_c_pulse` | Input | 1-bit | 確認按鈕邊緣脈衝（確認部署 / 發射射擊） |
| `sw_rot` | Input | 2-bit | 開關旋轉狀態輸入（控制 S1, S3 的部署方向） |
| `tick_10hz`, `tick_1hz` | Input | 1-bit | 定時除頻脈衝輸入 |
| `state_out` | Output | 4-bit | 當前遊戲狀態輸出給 `disp_mux` |
| `p1_ships_flat`, `p2_ships_flat` | Output | 64-bit | 扁平化的雙方船隻分佈暫存器數據 |
| `p1_hits_flat`, `p2_hits_flat` | Output | 64-bit | 扁平化的雙方擊中格暫存器數據 |
| `p1_misses_flat`, `p2_misses_flat`| Output | 64-bit | 扁平化的雙方未擊中格暫存器數據 |
| `cx_out`, `cy_out` | Output | 3-bit | 當前玩家操作游標的橫、縱座標（`cx`為1-7，`cy`為0-7） |
| `ship_id_out` | Output | 2-bit | 當前部署的船隻 ID (0 = 2格船, 1 = 3格船, 2 = L型船) |
| `rot_out` | Output | 2-bit | 當前部署船隻的旋轉姿態 |
| `p1_health_out`, `p2_health_out` | Output | 4-bit | 雙方的剩餘血量（滿血 8 格） |
| `marquee_idx_out` | Output | 5-bit | 當前跑馬燈字串的起始滾動索引值 |
| `swipe_col_out` | Output | 4-bit | 當前攻守交替全亮 Swipe 特效的行位置（0-8） |

### 💾 資料儲存 (Data Storage)
*   `state` (4-bit)：存儲 FSM 的當前狀態（共有 15 個狀態）。
*   `p1_ships`, `p2_ships` (各 64-bit)：以一維陣列表示 $8 \times 8$ 的棋盤，儲存各自船艦佔用的位置（1 為有船，0 為空格）。
*   `p1_hits`, `p2_hits` (各 64-bit)：儲存玩家射擊後且「擊中對手船隻」的位置。
*   `p1_misses`, `p2_misses` (各 64-bit)：儲存玩家射擊後但「落空」的位置。
*   `cx`, `cy` (各 3-bit)：當前游標的邏輯座標。
*   `p1_health`, `p2_health` (各 4-bit)：雙方生命值，初始化為 8。
*   `marquee_idx` (5-bit)：跑馬燈播放索引（0 到 18 循環）。
*   `swipe_col` (4-bit)：橫掃全亮動畫的目前處理行數（0 到 8）。
*   `delay_timer` (8-bit)：用於在 `FLASH` 全亮特效或切換狀態時進行精確計時。

### ⚙️ ⚙️ 演算法與控制邏輯
*   **有限狀態機控制（FSM）**：
    1.  `STATE_BOOT_ANIM` (0)：播放滾動 "BATTLESHIP"。任一鍵按下轉至 1。
    2.  `STATE_P1_DEPLOY_S1/S2/S3` (1, 2, 3)：P1 依序擺放 2格、3格、L型船。確認無衝突重疊後按確認鍵轉至下一階段。
    3.  `STATE_P1_FLASH` (4)：P1 部署完成，全畫面閃爍 1.5 秒。隨後清空游標，進入 P2 部署。
    4.  `STATE_P2_DEPLOY_S1/S2/S3` (5, 6, 7)：P2 依序擺放船隻。
    5.  `STATE_P2_FLASH` (8)：P2 部署完成，閃爍 1.5 秒。進入回合戰鬥。
    6.  `STATE_P1_TURN` (9)：P1 移动游標瞄準，確認後射擊 P2 的棋盤。若**擊中**，則更新 `p1_hits`，P2 血量減 1，**玩家獲得續射回合**；若**落空**，更新 `p1_misses`，轉入狀態 10（攻守交替動畫）。
    7.  `STATE_SWAP_TO_P2` (10)：播放由左至右橫掃全亮覆蓋畫面，結束後進入 P2 回合。
    8.  `STATE_P2_TURN` (11)：P2 瞄準射擊 P1。擊中更新 `p2_hits`，P1 血量減 1，續射；落空更新 `p2_misses`，轉入狀態 12（攻守交替動畫）。
    9.  `STATE_SWAP_TO_P1` (12)：播放橫掃全亮畫面，結束後返回 P1 回合。
    10. `STATE_P1_WIN` / `STATE_P2_WIN` (13, 14)：某方血量歸零時觸發，顯示勝負結算。按任意鍵重開機。
*   **動態邊界鉗制 (max_cx)**：在部署不同船艦或不同旋轉方向時，動態決定游標水平極限：
    $$\text{max\_cx} = \begin{cases} 
      6, & \text{S1 水平 (rot[0]=0)} \\
      5, & \text{S2 水平} \\
      7, & \text{S1 垂直 或 L型船 (S3)} 
    \end{cases}$$
    游標邏輯會依據 $\text{max\_cx}$ 進行 Clamp（鉗制）與 Cycle Wrap-around（循環回繞）。
*   **即時重疊碰撞檢測 (Overlap Check)**：
    部署時計算當前船艦展開所佔用的多個格子網格索引，對已佈置的 `ships` 暫存器進行查詢（例如 3 格水平船：`overlap = ships[cx*8+cy] || ships[(cx+1)*8+cy] || ships[(cx+2)*8+cy]`）。若有任何一格重疊，`overlap` 為高，`placement_valid` 鎖死為 0，此時確認按鈕無響應，防止重複放置。

---

## 5. 顯示編碼多工器：`disp_mux`
*   **主要功能**：系統的「顯示繪圖卡」，負責將遊戲主引擎的當前狀態、雙方的棋盤資訊、游標座標、以及各種特效與開機字型，合成為一個 64-bit 的二維像素矩陣（8x8），同時負責將邏輯座標轉換成實體七段顯示器的物理筆劃段碼。

### 📥 輸出/輸入介面 (I/O)
| 埠口名稱 | 方向 | 寬度 | 功能說明 |
| :--- | :--- | :--- | :--- |
| `state` | Input | 4-bit | 來自 `game_engine` 的當前狀態 |
| `blink_fast`, `blink_slow` | Input | 1-bit | 快、慢閃爍方波 |
| `p1_ships`, `p2_ships` | Input | 64-bit | P1 / P2 船隻位置暫存器組 |
| `p1_hits`, `p2_hits` | Input | 64-bit | P1 / P2 成功擊中對手的位置 |
| `p1_misses`, `p2_misses` | Input | 64-bit | P1 / P2 射擊落空的位置 |
| `cx`, `cy` | Input | 3-bit | 當前操作的游標座標 |
| `ship_id` | Input | 2-bit | 當前部署船隻的尺寸種類 |
| `rot` | Input | 2-bit | 當前船隻的旋轉狀態 |
| `marquee_idx` | Input | 5-bit | 滾動跑馬燈字串的起始位置 |
| `swipe_col` | Input | 4-bit | 攻守交換橫掃動畫列 |
| `matrix_out` | Output | 64-bit | 最終輸出給七段顯示器的 $8 \times 8$ 段碼矩陣 |

### 💾 資料儲存 (Data Storage)
*   **無內部暫存器**（純組合邏輯電路）。
*   內嵌 `get_char` 函數作為字符字型庫（將跑馬燈字母和 "LOSE" 轉成對應七段筆劃編碼）。

### ⚙️ 演算法與控制邏輯
*   **Column 0 玩家指示器注入**：
    在 `DEPLOY`、`TURN`、`SWAP` 等遊戲對戰狀態中，強制重寫最左側第 0 列的段碼數據 `matrix_out[7:0]`。
    *   若是 P1 回合，輸出 `8'h60` (顯示字形 `1`)；
    *   若是 P2 回合，輸出 `8'h37` (顯示字形 `2`)。
*   **部署預覽的疊加與快閃**：
    在部署階段，利用與 `game_engine` 相同的船隻展開算法計算當前船隻的點亮範圍，如果快閃訊號 `blink_fast` 為高，將這些點與已經擺放完畢的船隻暫存器 `p1_ships`/`p2_ships` 進行邏輯 `OR`，疊加寫入 `p_temp_ships`，並轉為 physical 引腳對應。
*   **戰鬥畫面渲染（常亮與慢閃）**：
    在回合戰鬥狀態下：
    $$\text{logical\_col}[i] = \text{hits}[i] \lor (\text{misses}[i] \land \text{blink\_slow})$$
    這意味著擊中點會恆亮，落空點會隨著 1Hz 的 `blink_slow` 方波慢速閃爍，而瞄準游標格則以 4Hz 快閃（`blink_fast`）疊加。
*   **物理與邏輯段碼重排列 (`to_physical` 函數)**：
    由於數碼管的 a-g、dp 引腳物理佈線與我們在邏輯上定義的 0-7 行（如 A 段為 0，G 段為 1，D 段為 2 等）順序不一致，此函數負責在最終輸出前，將邏輯格的 0-7 位重新排線映射到數碼管 a-g, dp 訊號位上，保證圖像正確顯示。

---

## 6. 七段顯示器動態掃描驅動：`seven_seg_displayer`
*   **主要功能**：接收 64-bit 的顯示矩陣，以約 1.5 kHz 的頻率對 EGo1 板載的兩組數碼管（共 8 顆）進行動態硬體掃描，並在切換時加入「消隱相位」以避免鬼影現象。

### 📥 輸出/輸入介面 (I/O)
| 埠口名稱 | 方向 | 寬度 | 功能說明 |
| :--- | :--- | :--- | :--- |
| `clk`, `rst_n` | Input | 1-bit | 時脈與重設 |
| `tick_1khz` | Input | 1-bit | 備用時脈（本設計已升級為內部定時，故懸空） |
| `matrix_in` | Input | 64-bit | 64-bit 的實體段碼矩陣（來自 `disp_mux`） |
| `an` | Output | 8-bit | 8 位數碼管共陰極選通訊號（低電平有效） |
| `seg` | Output | 8-bit | 右側 4 位共用段控制引腳（AN0 - AN3） |
| `seg_left` | Output | 8-bit | 左側 4 位共用段控制引腳（AN4 - AN7） |

### 💾 資料儲存 (Data Storage)
*   `clk_div` (17-bit)：內部時脈分頻計數器，取其 `clk_div[14]` 產生 $\sim 3050\text{Hz}$ 訊號。
*   `scan_state` (3-bit)：動態掃描狀態暫存器。
    *   `scan_state[0]`：消隱相位旗標（`1` 代表消隱，`0` 代表點亮）。
    *   `scan_state[2:1]`：當前選通的數碼管對索引（0 到 3）。

### ⚙️ 演算法與控制邏輯
*   **雙路並行掃描 (Dual Multiplexing)**：
    EGo1 將 8 個數碼管分為左 4 位與右 4 位，分別共用 `seg_left` 與 `seg` 段控制線。因此，掃描可以「兩兩並行」以降低閃爍感：
    *   Digit 對 0 (AN3 + AN7)：輸出 Column 4 與 Column 0 的段數據。
    *   Digit 對 1 (AN2 + AN6)：輸出 Column 5 與 Column 1 的段數據。
    *   Digit 對 2 (AN1 + AN5)：輸出 Column 6 與 Column 2 的段數據。
    *   Digit 對 3 (AN0 + AN4)：輸出 Column 7 與 Column 3 的段數據。
*   **消隱防鬼影演算法 (Blanking Phase)**：
    在 `tick_scan` 邊緣處，`scan_state` 自增 1。
    *   **消隱相**（`scan_state[0] == 1'b1`）：立刻將選通端設為關閉狀態 `an <= 8'b00000000`。此時計數器不會點亮任何數碼管。這段消隱時間容許上一位數的驅動電晶體完成關斷，將段引腳殘存的寄生電荷放電。
    *   **顯示相**（`scan_state[0] == 1'b0`）：根據 `scan_state[2:1]` 點亮對應陰極，並從 64-bit 矩陣中取出相應的 8-bit 資料送往 `seg` 和 `seg_left` 段引腳，呈現清晰畫面。

---

## 7. 血量條 LED 顯示驅動：`led_displayer`
*   **主要功能**：接收雙方的剩餘血量數值（0-8），並將其轉換成直覺式的「溫度計碼（條形圖）」點亮開發板上的 16 顆 LED 燈。

### 📥 輸出/輸入介面 (I/O)
| 埠口名稱 | 方向 | 寬度 | 功能說明 |
| :--- | :--- | :--- | :--- |
| `p1_health` | Input | 4-bit | 玩家一剩餘生命值 (0 到 8) |
| `p2_health` | Input | 4-bit | 玩家二剩餘生命值 (0 到 8) |
| `led` | Output | 16-bit | 16顆實體 LED 指示燈輸出 |

### 💾 資料儲存 (Data Storage)
*   **無內部暫存器**（純組合邏輯電路）。

### ⚙️ ⚙️ 演算法與控制邏輯
*   **溫度計碼轉換 (`health_to_bar` 函數)**：
    將數值解碼為條形累積長度。例如：
    *   血量為 `8` $\rightarrow$ `8'b11111111` (8顆全亮)
    *   血量為 `5` $\rightarrow$ `8'b00011111` (亮5顆)
    *   血量為 `1` $\rightarrow$ `8'b00000001` (亮1顆)
    *   血量為 `0` $\rightarrow$ `8'b00000000` (全滅)
*   **實體空間對稱分配**：
    將 P2 的血量條分配給左側 LED：`led[15:8] <= health_to_bar(p2_health);`
    將 P1 的血量條分配給右側 LED：`led[7:0] <= health_to_bar(p1_health);`
    完美貼合雙方玩家面對開發板時的物理左右操作位置。


# 🛠️ 顯示技術詳解 (8x8 棋盤映射)

由於七段顯示器只有 7 個筆劃段（A-G）外加小數點（DP），我們定義了以下對應關係將每一列（每個顯示器）的 8 格像素點與硬體段碼綁定：

```
       [A / Row 0]
       -----------
      |           |
[F /  |           | [B /
Row 3]|           | Row 5]
      |           |
       [G / Row 1]
       -----------
      |           |
[E /  |           | [C /
Row 4]|           | Row 6]
      |           |
       -----------  . [DP / Row 7]
       [D / Row 2]
```