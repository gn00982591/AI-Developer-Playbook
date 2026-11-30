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
Route → 所選路徑的規格／方案 → Apply → Verify → Review（依風險）→ Archive（需要時）
```

## 分流與完成條件

- 已選路徑時核對既有規格、Tasks 或方案及驗收條件。可在本次範圍補齊的缺口直接補齊，必要決策或來源待確認時列明受影響的工作。尚未分流時依 [Spec Engine Strategy](../docs/Spec_Strategy.md) 判斷，需先釐清需求才使用 requirement-intake。
- 大型、新系統或不確定需求優先 Spec Kit；既有系統正式變更優先 OpenSpec；小型明確功能保留 Lightweight。
- 正式產物由所選 Engine 管理，不另外建立同義 Playbook 文件；Engine 原生實作與 Playbook Stage 共用同一份 Tasks，不重複實作。
- 規則按當前階段載入，Archive 需要才執行；不要求兩套 Engine 同時運作。
- 核對驗收、完成必要驗證並列明限制；未執行或失敗不得宣告通過。

交付依 [驗證紀錄與接續](../agents/testing.md#驗證紀錄與接續) 記錄。

沿用 [來源核實](../agents/core.md#現行規格來源與決策核實) 的決策紀錄。涉及受保護端點或遷移時，從 [開發資安索引](../docs/security/README.md) 找到適用驗收。
