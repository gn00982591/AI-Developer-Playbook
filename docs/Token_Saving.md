# Token 節省原則

## 1. 不要重複掃描 Repository

核心原則：

```text
Scan once.
Document once.
Reuse afterward.
```

避免讓 Explore、Propose、Apply、Archive 每個階段都重新理解整個專案。

## 2. 每個階段沿用上一階段結果

```text
Explore
→ Findings

Propose
→ 使用 Findings

Apply
→ 使用 Spec / Tasks

Archive
→ 使用 Diff / Test Result
```

下一階段只在資訊明確不足時，才補充必要搜尋。

## 3. 不一定每次都跑完整流程

| 起點 | 從現有進度接續 |
| --- | --- |
| 問題位置或根因未明 | Explore 定位。只委託分析時交付 Findings。需實作時沿用或選定路徑，按需補方案。 |
| 已知問題與修改位置 | 沿用 Findings，補齊所選路徑缺少的規格、方案或驗收條件，再 Apply。 |
| 規格或小型修正方案已明確 | 直接 Apply，沿用既有驗收條件。 |

實作後執行範圍內的必要 Verify。任務或 Preset 要求時接續 Review，已完成且需要歸檔時再 Archive。驗證失敗或缺少環境時，保留結果與續作條件。

## 4. 控制搜尋範圍

避免：

- 超出委託範圍的全庫掃描。全面審查以固定提交的完整檔案樹為範圍，每檔核對一次並沿用證據。
- 無關 Dependency 分析。
- 重複解釋整個系統。
- 無關 Refactor。
- 不必要的長篇輸出。
- Archive 階段重新讀大量 Source Code。

優先：

- Search first。
- Read only relevant files。
- Minimal change。
- Minimal test scope。
- Reuse previous findings/spec/tasks。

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

最小修改不只是降低風險，也能同時降低：

- 搜尋範圍
- 讀檔數量
- 修改檔案數量
- Diff 大小
- Test 範圍
- Agent reasoning
- Token 使用量
