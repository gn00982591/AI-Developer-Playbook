# Token 節省原則

## 1. 不要重複掃描 Repository

先確認專案、版本與任務範圍。依 [Token Saving Rules](../agents/token-saving.md) 接續既有紀錄，避免每個階段重掃。

## 2. 每個階段沿用上一階段結果

長文件先看標題與導引，保留前置條件、驗收與必要引用。只查版本時定位 CHANGELOG.md 的版本標題，找路徑時搜尋 Repository_Structure.md 的檔名。需要完整審查時逐項核對全文。

## 3. 不一定每次都跑完整流程

| 起點 | 從現有進度接續 |
| --- | --- |
| 問題位置或根因未明 | Explore 定位。只委託分析時交付 Findings。需實作時沿用或選定路徑，按需補方案。 |
| 已知問題與修改位置 | 沿用 Findings，補齊所選路徑缺少的規格、方案或驗收條件，再 Apply。 |
| 規格或小型修正方案已明確 | 直接 Apply，沿用既有驗收條件。 |

實作後執行範圍內的必要 Verify。任務或 Preset 要求時接續 Review，已完成且需要歸檔時再 Archive。驗證失敗或缺少環境時，保留結果與續作條件。

## 4. 控制搜尋範圍

全面審查固定提交的完整檔案樹，每檔核對一次並沿用證據。其他任務先搜尋命中位置，只展開必要上下文與相依項目。長紀錄引用原始位置，回報結論與缺口。

## 5. 各階段的 Token 控制重點

### Explore

只探索必要範圍，找到與需求直接相關的呼叫鏈即可。

### Propose

直接使用 Explore Findings，不重新掃描 Repository。

### Apply

以 Change Spec、Tasks 與 Affected Files 為主要上下文；只有遇到缺漏、編譯錯誤或必要依賴時才擴大搜尋。

### Archive

只依據 Spec、Tasks、Git Diff、Build/Test Result 歸檔，不重新做需求分析或全面讀程式。

## 6. 最小修改原則

限定變更與測試範圍，涵蓋必要回歸。避免無關重構、重述整個系統及重貼長輸出。
