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
# implement
```mermaid
graph TD
    %% 定義輸入
    subgraph Physical_IO [實體硬體介面]
        BTNS[實體按鈕 上/下/左/右/中]
        CLK_IN[全域時脈 50MHz]
    end

    %% 時鐘管理
    CLK_IN --> ClockDiv[Clock Divider / Timer]
    ClockDiv -->|掃描時脈| SegDriver
    ClockDiv -->|1Hz/2Hz| GameEngine
    ClockDiv -->|動畫速度| PatternDec

    %% 輸入處理
    BTNS --> BtnReader[ButtonInputReader]
    BtnReader -->|Clean_Btn_Press| GameEngine

    %% 核心控制模組
    subgraph Core_Logic [核心處理區]
        GameEngine[GameEngine / FSM]
        
        %% 內部儲存
        GameEngine --- BoardRegs[(Player Boards 8x8 Regs)]
        GameEngine --- ShipCounts[reg shipLeftCount]
    end

    %% 顯示調度 (這是你最需要明白的地方)
    GameEngine -->|CurrentState| DispMUX{Display Data MUX}
    
    BoardRegs -->|棋盤資料| DispMUX
    PatternDec[PatternDecoder] -->|動畫/字體碼| DispMUX
    
    %% 動畫控制
    GameEngine -->|Start_Anim_Trigger| PatternDec
    PatternDec -->|Anim_Done_Signal| GameEngine

    %% 輸出模組
    DispMUX -->|Final_8x8_Data| SegDriver[SevenSegDisplayer]
    ShipCounts -->|16-bit| LedDisp[LedDisplayer]

    %% 實體輸出
    SegDriver --> RealSegs[8顆七段顯示器]
    LedDisp -->|亮燈訊號| RealLEDs[16顆LED]

    %% 樣式美化
    style GameEngine fill:#f96,stroke:#333,stroke-width:4px
    style DispMUX fill:#69f,stroke:#333,stroke-width:2px
    style BoardRegs fill:#fff,stroke:#333
```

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