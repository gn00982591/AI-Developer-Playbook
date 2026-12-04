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

有使用者畫面的新功能，先提供核心畫面與操作流程給需求方確認。需求方提出調整時，修正後再確認；已有本版確認紀錄時可直接沿用。純後端功能略過畫面確認。

Apply 依序完成適用項目：Table → SP → 查詢呈現（優先使用已完成的元件）→ Entity Update。沿用既有 Table 或 SP 時，核對其符合本次需求即可。在 Tasks 指明 Entity Update 涉及模型映射、資料寫回或兩者。純後端功能略過查詢呈現。只委託其中一步時，核對前置條件後僅執行該步並驗證交付。

## 分流與完成條件

- 已選路徑時核對既有規格、Tasks 或方案及驗收條件。可在本次範圍補齊的缺口直接補齊，必要決策或來源待確認時列明受影響的工作。尚未分流時依 [Spec Engine Strategy](../docs/Spec_Strategy.md) 判斷，需先釐清需求才使用 requirement-intake。
- 大型、新系統或不確定需求優先 Spec Kit；既有系統正式變更優先 OpenSpec；小型明確功能保留 Lightweight。
- 正式產物由所選 Engine 管理，不另外建立同義 Playbook 文件；Engine 原生實作與 Playbook Stage 共用同一份 Tasks，不重複實作。
- 規則按當前階段載入，Archive 需要才執行；不要求兩套 Engine 同時運作。
- 核對驗收、完成必要驗證並列明限制；未執行或失敗不得宣告通過。

交付依 [驗證紀錄與接續](../agents/testing.md#驗證紀錄與接續) 記錄。

沿用 [來源核實](../agents/core.md#現行規格來源與決策核實) 的決策紀錄。涉及受保護端點或遷移時，從 [開發資安索引](../docs/security/README.md) 找到適用驗收。
