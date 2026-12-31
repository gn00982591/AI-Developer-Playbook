# Token 節省原則

## 共用範本任務索引 / Shared template index

只有共用範本可選讀。必讀範本檔首至首個管理區塊前及 update-playbook 全段。專案入口完整讀取。合併適用項與相依規則，不明讀全文。
Shared template only. Read the template header before the first managed block, this index and all of update-playbook. Read project instructions fully. Combine applicable sections and dependencies. If unclear read all.

- 需求至審查 / Requirements through review → main-specs
- 改碼或審查 / Code changes or review → security-workflow, code-comments
- 規格或紀錄 / Specs or records → document-maintenance
- 進度或控版 / Progress or tracking → document-maintenance, project-progress, weekly-report
- 建立、接續、整理 / Setup, resume, organize → project-setup + 進度 / progress
- 週報 / Weekly → weekly-report
- 會議 / Minutes → meeting-minutes
- 資料存取 / Data access → Data Access References
- 產檔或清理 / Output or cleanup → 工作暫存位置、暫存清理與工具保護
- Preset → Recommended Playbook Preset, Preset Materialization
- 驗收 / Verification → Validation Notes
- 建檔 / Project configuration → 全文 / full file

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

## 建議啟動指令 / Start a task

```text
先讀專案 AGENTS.md，依 Preset / Stage 優先用指定 Snapshot，按需補讀 Playbook。
Read project AGENTS.md first. For this Preset / Stage, prefer the designated Snapshot and load missing Playbook rules as needed.
```

## 量測範圍 / Measurement scope

`tools/measure_context.py` 用 o200k_base 比較固定版本全文、目前全文與共用範本分段讀取，含索引與固定模組。長度與重複提示只供審查，勿刪必要規則。實際客戶端若載入全文，應看全文欄。專案指令、模型輸出與工具歷程另計。

`tools/measure_context.py` compares a pinned baseline, full current files and selected shared sections including the index and fixed modules using o200k_base. Review length and duplicate notices without removing required rules. Use full counts for clients loading whole files. Project instructions, model output and tool history are excluded.
