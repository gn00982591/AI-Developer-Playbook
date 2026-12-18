# AGENTS.md Template

本模板用於每個實際專案的專屬規則。中央通用規則由 `AI-Developer-Playbook` 管理；此檔只保存該 Project 的差異。

## Playbook Location

- Playbook 根目錄：`.agents/AI-Developer-Playbook/`。
- 本文件的 `presets/`、`agents/` 路徑相對於上述 Playbook 根目錄。
- Playbook 保持獨立控版；只按任務讀取所需規則。

## Runtime Rule Loading

開始任何任務前：

1. 先讀取本 Project 根目錄的 `AGENTS.md`。
2. 若存在 `.ai-rules/`，再讀取其中所有本次任務需要的 Markdown 規則檔。
3. 未使用 Snapshot 時，依本次 Preset / Stage 從 `.agents/AI-Developer-Playbook/` 讀取對應規則；使用 Snapshot 時，優先沿用其中所需規則。
4. 不要因為引用 Playbook，就重新讀取整個 `AI-Developer-Playbook` Repository。
5. 只有本次需要的規則尚未載入時，才從 Playbook 補讀對應模組。

規則優先順序：

```text
1. 使用者本次明確指示
2. Project AGENTS.md
3. Project .ai-rules/
4. Playbook 通用預設
```

建議啟動指令：

```text
請先讀取專案根目錄 AGENTS.md，再依本次 Preset / Stage 讀取 .agents/AI-Developer-Playbook/ 的對應規則。
若使用 Snapshot，優先讀取 .ai-rules/ 中本次所需規則，不要重新掃描整份 Playbook。
```

<!-- ai-developer-playbook:security-workflow -->
## 開發資安流程

新增、修改或審查程式時，先讀開發資安索引，再依變更入口、資料、操作者及外部依賴載入適用主題。使用 Snapshot 時優先讀 `.ai-rules/security/README.md`；其他情況讀 `.agents/AI-Developer-Playbook/docs/security/README.md`。在既有方案、實作、驗證與交付紀錄中記錄適用控制、結果與缺口。直接從任一 Stage 開始時，沿用本次任務已有的判斷與證據。
<!-- /ai-developer-playbook:security-workflow -->

<!-- ai-developer-playbook:code-comments -->
## 程式註解與技術說明

新增、修改或審查程式時，先讀取專案既有的註解規範，並檢查受影響的註解、資料契約與 README。若專案未指定規範，使用 `.agents/AI-Developer-Playbook/agents/code-comments.md`。集中補寫時依該流程盤點並記錄驗證結果。
<!-- /ai-developer-playbook:code-comments -->

<!-- ai-developer-playbook:document-maintenance -->
## 規格、工作紀錄與日常回填

管理與開發 Agent 共用已安裝 Playbook 的規則。整理規格或工作紀錄時，讀取 `agents/core.md` 的「規格拆檔與工作紀錄」。回填進度時，讀取 `agents/project-progress.md` 的「更新流程」。使用 Snapshot 時優先讀其中對應的條文，舊快照缺少條文時從已安裝的 Playbook 補讀。

在本專案入口填入規格索引、Markdown 待辦、完成紀錄位置、主管 Excel 路徑與追蹤編號方式，供兩種 Agent 定位同一筆紀錄。
<!-- /ai-developer-playbook:document-maintenance -->

<!-- ai-developer-playbook:project-progress -->
## 專案進度與追蹤表

建立、接續專案、專案控版、整理專案資料夾或更新進度時，載入專案進度規則。使用 Snapshot 時優先讀 `.ai-rules/project-progress.md`；未使用 Snapshot 或 Snapshot 無同名檔時，讀 `.agents/AI-Developer-Playbook/agents/project-progress.md`。建立或整理專案時，先依該規則判定專案類型、工作線與目前階段，再執行交辦事項。每個專案須維護 Excel 追蹤表，更新進度時同步更新 MD 與 `.xlsx`。
<!-- /ai-developer-playbook:project-progress -->

<!-- ai-developer-playbook:weekly-report -->
## 週報

產出、整理或更新週報時，載入 `.agents/AI-Developer-Playbook/agents/weekly-report.md`。若也更新進度，同時載入專案進度規則，依兩份規則處理三份文件的核對、交付及補件續作。使用 Snapshot 時優先讀所需的同名規則，缺少時從已安裝的 Playbook 補讀。
<!-- /ai-developer-playbook:weekly-report -->

<!-- ai-developer-playbook:meeting-minutes -->
## 會議紀錄

整理會議筆記或逐字稿時，載入 `.agents/AI-Developer-Playbook/agents/meeting-minutes.md`，依六大分類整理，預設交付逐頁檢查過的 PDF。使用 Snapshot 時優先讀同名規則，缺少時從已安裝的 Playbook 補讀。
<!-- /ai-developer-playbook:meeting-minutes -->

<!-- ai-developer-playbook:project-setup -->
## 專案範本與資料夾

建立、接續或整理專案前，從已安裝 Playbook 的 `agents/project-progress.md` 讀取「專案建立與資料歸類」。這一步直接使用已安裝版本，包含舊版 `.ai-rules/` Snapshot 的專案。從本專案或子專案入口確認正式範本、資料夾結構與內容範圍，再開始產檔。專案進度 Excel 未另有適用的指定範本時，採用已安裝 Playbook 的紅色抬頭範本 `.agents/AI-Developer-Playbook/templates/project-progress.xlsx`。
<!-- /ai-developer-playbook:project-setup -->

<!-- ai-developer-playbook:main-specs -->
## 主規格

需求討論、設計、實作或審查時，先讀本專案指定的主規格索引，預設查 `main-specs/README.md`。沿索引讀完受影響的條文、必讀相依與驗收。索引缺項時回查既有權威來源，記錄仍缺的來源或決策。詳細流程見 `.agents/AI-Developer-Playbook/docs/Main_Spec_Workflow.md`。
<!-- /ai-developer-playbook:main-specs -->

## 工作暫存位置

建立工作暫存前，讀取已安裝 Playbook 的 `docs/Temporary_Cleanup.md`「工作暫存與正式交付」。使用 Snapshot 時亦同。本機暫存根目錄可在個人全域 `AGENTS.md` 指定，未指定時依該流程選址。

## 暫存清理與工具保護

Agent 執行暫存、下載、轉檔、測試產物、快取或空資料夾清理前，先讀取已安裝 Playbook 的 `.agents/AI-Developer-Playbook/docs/Temporary_Cleanup.md`，依該流程確認授權範圍、保護工具與來源，並驗證清理結果。使用 Snapshot 的專案也從已安裝 Playbook 讀取本流程。

## 專案指定來源（有指定時填寫）

- 正式範本（含用途與可開啟路徑）：
- 主規格索引（預設 `main-specs/README.md`，既有索引可指定實際路徑）：
- 已確認的資料夾結構或流程入口：
- 內容範圍（例如支援案的 `Include only support-related content.`）：

## Project Overview

- Project Name:
- Purpose:
- Main Modules:

## Tech Stack

- Backend:
- Frontend:
- Database:
- Other:

## Build / Test

依實際工具填寫版本、用途、指令與更新界線。

```text
# 填入本專案實際可執行的 Build / Test 指令
```

## Folder / Architecture Notes

- 主要入口：
- Service / Domain：
- Data Access：
- Database / SP：
- External Integrations：

## Project-specific Rules

- 僅填本專案特有規則。
- 不重複中央 Playbook 的通用規則。
- 不保存帳號、密碼、Token、Connection String 或機密資料。

## Business Constraints

- 待填。

## Database Rules

- 待填。

## Validation Notes

- 權威業務來源、有效規格及決策追蹤入口（適用時）：
- 受控快照位置與版本紀錄（適用時）：
- 驗證證據位置與執行身分（依專案環境）：
- 驗證及交接格式依已安裝 Playbook 的 `agents/testing.md`「驗證紀錄與接續」。

## Recommended Playbook Preset

依任務選擇，例如：

- Bug Fix：`presets/bug-fix.md`
- New Feature：`presets/new-feature.md`
- SQL Change：`presets/sql-change.md`
- System Design：`presets/system-design.md`

## Preset Materialization

日常 Runtime 直接從專案內的 Playbook 按需讀取 Preset / Stage 規則。只有使用 Snapshot 相容模式時，才將 Preset 所列的 `agents/*.md` 與共用資安目錄同步到本 Project 的 `.ai-rules/`。

例如 Bug Fix：

```text
.ai-rules/
├─ core.md
├─ data-access.md
├─ explore.md
├─ apply.md
├─ frontend.md
├─ testing.md
└─ token-saving.md
```

Snapshot 需要更新時才同步 `.ai-rules/`；同一任務切換 Stage 不重建規則，`AGENTS.md` 保持不變。

## Data Access References

- 資料庫總索引：docs/data-access/README.md（已有正式入口時填入實際位置）。
- 各資料庫索引：由總入口連結；資料庫與 Context 分別記錄，不假設一對一。
- 跨資料庫流程：有涉及才記錄來源、目標、關聯鍵與交易／一致性策略。
- 資料存取任務套用 Playbook agents/data-access.md；Snapshot 使用 .ai-rules/data-access.md。
- 產生／重新產生／修改資料存取程式時，同步相關 MD；來源未確認的內容標記待確認。
- 專案物件與來源位置留在本 Project，不回填中央 Playbook，不保存帳密或完整 Connection String。

<!-- ai-developer-playbook:update-playbook -->
## 更新 Playbook

使用者下達「更新 Playbook」時執行以下流程。詢問用法時只需說明。

1. 遵循本次指定的版本與範圍。預設更新已設定的本機共用安裝，沒有共用設定時僅處理目前專案未鎖版的 `.agents/AI-Developer-Playbook/`。保留指定來源、版本、Preset、自訂規則與 Snapshot。目標不明時先詢問。
2. 確認 Git、儲存庫根目錄、origin 指向 github.com/gn00982591/AI-Developer-Playbook、分支、HEAD、版本和工作目錄。從 GitHub Releases 找最新正式版，核對遠端標籤與實際提交。來源異常、無正式版或無法核實時停止並回報。
3. 已在目標提交時直接驗證。否則只在乾淨且可快轉的正常追蹤分支取得並核實標籤後，以 git merge --ff-only 快轉至該提交。遇本機修改、分歧、超前或權限問題時保留現況，說明阻礙。不可重設或降版。
4. 核對 HEAD、工作目錄及 templates/AGENTS.md，依前後提交差異讀取異動規則，確認移除或改名的影響。回報前後版本、提交、Release 連結與驗證結果。
5. 即使共用版本已是最新，也要唯讀檢查專案規則。優先使用本機指定的專案根目錄，未指定時從目前工作區辨識專案。若無法確認範圍，列出已檢查範圍並詢問缺少的根目錄，不掃描整台電腦，跳過 .ai-output/。依各專案 AGENTS.md 與實際載入順序，比對生效規則與正式版對應內容，包含指定版本、.ai-rules/ Snapshot 和自訂覆寫。優先檢查本次異動及週報格式，已是最新版時仍檢查既有差異。
6. 分開回報共用版本驗證與各專案檢查結果。列出掃描範圍、規則來源、檔案差異、週報格式是否生效及判斷依據。無法驗證時標示待確認。對未生效項目列出衝突、建議同步檔案及可直接使用的同步與驗證提示詞。未另獲授權不得修改專案設定或 Snapshot。
<!-- /ai-developer-playbook:update-playbook -->
