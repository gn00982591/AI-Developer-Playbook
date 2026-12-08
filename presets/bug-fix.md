# Preset: Bug Fix

適用於 Bug 修正，也可接續 Review 已定位且已授權修正的 Findings。

## 載入規則

- `agents/core.md`
- `agents/data-access.md`（涉及資料存取時套用；Snapshot 一併複製）
- `agents/explore.md`
- `agents/apply.md`
- `agents/dotnet.md`（涉及 .NET 變更時套用；Snapshot 一併複製）
- `agents/testing.md`
- `agents/frontend.md`（涉及前端或集中語系資料來源時套用；Snapshot 一併複製）
- `agents/token-saving.md`

## 建議流程

```text
確認根因與影響範圍 → 沿用或選定實作路徑 → Apply → Verify
```

根因未明才 Explore。已有 Findings 時先核對原始症狀、根因與受影響入口，只補查缺口。小型明確修正採 Lightweight。正式行為變更、影響擴大或需求不確定時，依 [Spec Engine Strategy](../docs/Spec_Strategy.md) 判斷路徑。核對所選路徑的實作依據與驗收條件後修改，必要時接續 Review 或 Archive。

## 完成條件

核對原始症狀、預期行為與受影響路徑，執行必要回歸驗證；分別列出已通過、失敗與未執行項目，未驗證不得宣告修正完成。

交付依 [驗證紀錄與接續](../agents/testing.md#驗證紀錄與接續) 記錄。
