# Preset: Review Lite

適用於希望 Agent 再檢查一次，但只審查本次變更、避免大量 Token 的情況。

## 載入規則

- `agents/core.md`
- `agents/data-access.md`（涉及資料存取時套用；Snapshot 一併複製）
- `agents/code-review.md`
- `agents/frontend.md`（涉及前端或集中語系資料來源時套用；Snapshot 一併複製）
- `agents/token-saving.md`

## 檢查範圍

1. 優先檢查目前 `git diff`、指定 Commit 或指定檔案。
2. 只列出明確錯誤、回歸風險、資料一致性、安全性與必要測試缺口。
3. 不摘要正常程式碼，不重新分析整個 Repository。
4. 若必須讀取 Diff 以外的檔案，先說明原因並限制在直接相依範圍。
5. Review 結論最多列出 10 項，依風險排序。

## 建議流程

```text
Diff 或指定產物 → Findings → 必要時局部驗證 → 交付審查結果
```

預設只載入本 Preset 所列規則。只委託複查時，交付依風險排序的 Findings，指出位置、影響、必修或待驗項目及已做的局部驗證。若本次也已授權修正，帶著原 Findings 與驗證結果接續 [Bug Fix](bug-fix.md)，修正後重驗受影響行為。使用 Snapshot 時，保留已載入的規則，從專案已安裝的 Playbook 補讀 Bug Fix 所需的 Explore、Apply 或 Testing 模組。

正式變更按需引用 Engine 產物與驗收；Lightweight 核對已確認方案。程式審查、規格一致性與實測結果分開回報；維持 Diff 優先及最多 10 項 Findings，不額外執行完整 Engine 流程。

涉及受保護 API、升級或退役時，從 [開發資安索引](../docs/security/README.md) 核對相關驗收。若有實測或交接，沿用 [驗證紀錄與接續](../agents/testing.md#驗證紀錄與接續) 格式。
