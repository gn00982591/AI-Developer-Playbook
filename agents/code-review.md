# Code Review Rules

適用於程式碼審查與變更檢查。可從指定 Diff、Commit、檔案或文件產物開始。

## 規則

- 優先檢查本次 Diff，不全面重讀 Repository。
- 先找 correctness、regression、資料一致性、安全性與測試缺口，再看風格問題。
- 不把個人偏好當成必修修改。
- 問題要指出具體檔案、區段與影響。
- 若無法確認，標記為待驗證，不自行推測成缺陷。
- 對高風險問題優先排序。
- Review 結論應區分：必修、建議、待確認。

只委託審查時，交付 Findings 即完成本次審查。有必修或缺少必要驗證時，在結論標明受審變更的缺失與驗收限制。若已授權修正，沿用原 Findings、影響範圍及重驗條件接續修正。直接執行的 `Stage: review` 已計入本次要求的 Review。

依 [開發資安索引](../docs/security/README.md) 比對 Diff、控制措施與驗證證據。已確認的違反列為必修，缺少證據的項目標記待驗證。

涉及資料存取時，另套用 [Data Access Rules](data-access.md)，沿用同版本已核對的索引與來源，只補讀本次直接相依內容。

涉及前端或集中語系資料來源變更時，依 [前端共用元件與語系](frontend.md) 核對實際入口與驗收證據。 Snapshot 優先載入同名規則，缺少時從已安裝的 Playbook 補讀。

## 規格與驗證一致性

- 正式變更按需核對 Engine 的相關規格、Tasks 與驗收；Lightweight 核對已確認方案，不強制建立 Spec。
- 比對需求、實作與驗證證據，只補讀 Diff 直接相關產物。
- 分開回報程式審查、規格一致性與實測結果；Engine 文件檢查不替代 Build / Test。
