# Preset: New Feature

適用於新增功能或需求範圍較完整的變更。

## 載入規則

依目前工作選讀。每個階段的結果回寫同一份 Tasks／方案。

**範圍與方案**
- `agents/core.md` 核實來源與決策。
- `agents/explore.md` 釐清現況。
- `agents/propose.md` 確定方案與驗收。

**實作與功能資料**
- `agents/apply.md` 核對步驟順序與完成條件。
- `agents/dotnet.md` 涉及 .NET 變更時讀；Snapshot 一併複製。
- `agents/frontend.md` 涉及畫面、元件或集中語系時讀。
- `agents/data-access.md` 涉及 Table、SP、映射或資料寫回時讀。
- `agents/sql.md` 新增或修改 Table／SP 時讀。

**驗證與接續**
- `agents/testing.md` 核對各項驗收證據。
- `agents/token-saving.md` 開工、續作與交付時核對進度。
- `agents/archive.md` 需要歸檔時讀。

## 建議流程

```text
Route → 規格／方案審查 → UI First → UI Confirm → Apply → Verify → Review（依風險）→ Archive（需要時）
```

先核對本版規格或方案的審查結果。待審時記下負責人與下一步，需修正時回原方案，通過後才進入 UI 或後端實作。有畫面先由需求方確認本版畫面與操作，首次確認與重新確認均適用同一分流：畫面或實作偏離原方案時，保留 Tasks 原預期值，依原驗收條件修正並重驗，通過後回原入口確認。僅微調版面且符合原方案時，調整後再確認。只有變更已核准要求才送審，通過後更新 Tasks 再確認。純後端略過畫面步驟。Apply 依序處理適用的 Table → SP → 查詢呈現 → Entity Update；各步驗收依 [Apply](../agents/apply.md#新功能實作順序)。

## 分流與完成條件

- 沿用已選 Engine 的規格與 Tasks，或 Lightweight 方案。未分流時依[規格策略](../docs/Spec_Strategy.md)選路徑，需求仍待釐清才用 requirement-intake。
- 只有可獨立實作或驗收、且有專屬資料的子功能才分檔。沿用專案既有功能 MD；Tasks 保留子項、文件連結與驗收狀態。共用定義只維護一處。
- 補齊範圍內缺口；必要決策或來源不足時記下受影響項目。只委託單步時依該步驗收交付。
- 開工、續作與交付皆依[階段接續](../agents/token-saving.md#階段接續)核對同一份任務紀錄。驗證細節見[驗證紀錄與接續](../agents/testing.md#驗證紀錄與接續)。

沿用[已核實決策](../agents/core.md#現行規格來源與決策核實)。受保護端點或遷移依[開發資安索引](../docs/security/README.md)驗收。
