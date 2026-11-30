# Preset: Requirement Intake

適用於單獨委託需求整理，或實作前仍須釐清目標、來源與影響的任務。

## 目標

先整理需求來源與不確定性，再決定後續 Spec Engine；不要在入口階段重做完整 spec / plan / tasks。

## 建議 Workflow

```text
Collect
→ Clarify
→ Analyze Impact
→ Diagram（需要才做）
→ Route
```

## 載入規則

- `agents/core.md`
- `agents/data-access.md`（涉及資料存取時套用；Snapshot 一併複製）
- `agents/explore.md`
- `agents/diagramming.md`（需要圖表時）
- `agents/token-saving.md`

## Requirement Workspace

若需求來自訪談、文件、截圖、既有 UI 或多輪討論，可建立 `requirements/` 工作區保存來源與分析。

詳細結構與責任：`docs/Spec_Strategy.md`。

## Router

### Spec Kit

新系統、大型新功能或需求仍有明顯不確定性時，優先用 Spec Kit 建立實作所需的規格、規劃與 Tasks。

### OpenSpec

選擇條件：既有系統的中小型正式變更，需要 Current Truth / Delta Change 與正式變更紀錄。

### Lightweight Flow

小型且明確的新功能、Bug 或 SQL/UI/Validation 調整可採 Lightweight，依已確認的方案與驗收條件實作。

## 完成條件

至少確認：

- 問題或需求目標。
- 已知範圍。
- 主要來源、有效規格與未裁決差異，依 [來源核實](../agents/core.md#現行規格來源與決策核實) 核對。
- 重要未確認事項。
- UI / Business / Data / State 影響（有涉及才整理）。
- 建議後續路徑及理由。若仍缺分流依據，列出需要哪份來源或哪項決策。

只委託需求整理時，交付以上結果即完成。委託範圍含實作時，已選路徑就接續既有規格、方案與 Tasks，尚未選定才依 Router 分流。影響實作的來源或決策仍缺時，先交付已確認內容，待條件具備再續作。

## 限制

- 不因為使用本 Preset 就建立全部 Requirement Workspace 子資料夾。
- 不複製 Spec Kit / OpenSpec 已管理的正式 Artifact。
- 不把 Pending / Assumption 寫成已確認需求。
- 不為了畫圖重新掃描已確認內容。
