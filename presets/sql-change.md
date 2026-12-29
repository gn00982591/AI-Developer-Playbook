# Preset: SQL Change

適用於 Stored Procedure、SQL 查詢、資料表欄位與資料庫邏輯變更。

## 載入規則

- `agents/core.md`
- `agents/data-access.md`（涉及資料存取時套用；Snapshot 一併複製）
- `agents/sql.md`
- `agents/apply.md`
- `agents/dotnet.md`（涉及 .NET 變更時套用；Snapshot 一併複製）
- `agents/testing.md`
- `agents/token-saving.md`

## 建議流程

為避免人為指令錯誤或 AI 誤判導致重要資料遺失或誤改，SQL 與 BPCS 均須遵循[手動變更流程](../docs/security/SQL_Manual_Execution.md)。Apply 與 Verify 均不得代為執行變更。

```text
確認影響範圍 → 唯讀核對 → 有變更時交付 SQL 給使用者手動執行 → 唯讀驗證
```

位置不明先 Explore，變更較大時用 Propose 補齊方案。若必要的資料或 SQL 來源尚缺，列出受影響的判斷及所需來源，取得後接續。

## 分流與完成條件

若 SQL 變更屬於新功能，先依[新功能流程](new-feature.md#建議流程)核對本版方案已通過審查及適用的 UI 確認。待審時記下負責人與下一步，通過後只執行受託的 SQL 步驟。

已選定路徑時沿用既有規格、Tasks 或方案，核對驗收條件後實作。尚未分流的小型明確 SQL 調整採 Lightweight，正式變更依 [Spec Engine Strategy](../docs/Spec_Strategy.md) 選擇 Engine。

驗證受影響資料與行為，依 data-access 規則同步資料存取 MD；未執行項目與限制明列。

交付依 [驗證紀錄與接續](../agents/testing.md#驗證紀錄與接續) 記錄。

涉及初始化、升級或退役時，依 [遷移與退役](../docs/security/套件建置與部署.md#遷移與退役) 核對驗收。
