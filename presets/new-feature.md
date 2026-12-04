# Preset: New Feature

適用於新增功能或需求範圍較完整的變更。

## 載入規則

- `agents/core.md`
- `agents/data-access.md`（涉及資料存取時套用；Snapshot 一併複製）
- `agents/explore.md`
- `agents/propose.md`
- `agents/apply.md`
- `agents/testing.md`
- `agents/archive.md`
- `agents/frontend.md`（涉及前端或集中語系資料來源時套用；Snapshot 一併複製）
- `agents/token-saving.md`

## 建議流程

```text
Route → 規格／方案審查 → UI First → UI Confirm → Apply → Verify → Review（依風險）→ Archive（需要時）
```

有畫面先由需求方確認本版畫面與操作，需調整時修正再確認。純後端略過畫面步驟。Apply 依序處理適用的 Table → SP → 查詢呈現 → Entity Update；各步驗收依 [Apply](../agents/apply.md#新功能實作順序)。

## 分流與完成條件

- 沿用已選 Engine 的規格與 Tasks，或 Lightweight 方案。未分流時依[規格策略](../docs/Spec_Strategy.md)選路徑，需求仍待釐清才用 requirement-intake。
- 只載入當前階段規則並補齊範圍內缺口；必要決策或來源不足時記下受影響項目。只委託單步時依該步驗收交付。
- 開工、續作與交付皆依[階段接續](../agents/token-saving.md#階段接續)核對同一份任務紀錄。驗證細節見[驗證紀錄與接續](../agents/testing.md#驗證紀錄與接續)。

沿用[已核實決策](../agents/core.md#現行規格來源與決策核實)。受保護端點或遷移依[開發資安索引](../docs/security/README.md)驗收。
