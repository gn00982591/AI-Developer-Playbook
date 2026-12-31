# AGENTS.md Template

本檔記錄專案差異。

## Playbook Location

Playbook 根目錄為 `.agents/AI-Developer-Playbook/`，`presets/`、`agents/` 相對於此。

## Runtime Rule Loading

每次任務先讀專案根目錄 `AGENTS.md`，再讀 `.ai-rules/` 內所有適用的 Markdown 規則。依 Preset / Stage 優先用指定 Snapshot，僅從指定版 Playbook 補讀缺少的必要模組，勿掃全庫。
同一任務中，來源、版本及內容確認未變且全文仍在上下文時沿用。切換 Stage 只補讀新增或變更的規則。內容缺漏或不確定時重讀相關原文。工具先回傳命中行與路徑，按需展開，保留必要驗證證據。

長文件先查導引或標題（排除程式碼區塊），讀至下一個同級或更高標題前，補齊開頭共通規則、上層條件、相依規則與驗證要求。查版本、路徑、範例時直接定位版本號、檔名或案例。文字足夠時略過重複圖示。全文審查、指定必讀或範圍不明時完整讀取。

建立或修改 Git 提交訊息、PR 標題或 squash 訊息前，所有 Preset 與 Stage 均依上述版本及 Snapshot 規則載入 `agents/git.md`，套用共用英文訊息格式及專案 scope。對話語言維持原設定。

規則優先順序：

```text
1. 使用者本次明確指示
2. Project AGENTS.md
3. Project .ai-rules/
4. Playbook 通用預設
```

優先順序用於選取適用規則。不得以覆寫、路徑或版本差異越過全域安全底線。專案若核准隔離測試或例行發布，記錄核准依據、環境識別、允許範圍、有效條件與失效處理。不填入密碼或完整連線字串。未指定不繼承其他專案例外。

建議啟動指令：

```text
先讀專案 AGENTS.md，依 Preset / Stage 優先用指定 Snapshot，按需補讀 Playbook。
Read project AGENTS.md first. For this Preset / Stage, prefer the designated Snapshot and load missing Playbook rules as needed.
```

## 共用範本任務索引 / Shared template index

只有共用範本可選讀。必讀檔首至本節及 update-playbook 全段。專案入口完整讀取。合併適用項與相依規則，不明讀全文。
Shared template only. Read through this index and all of update-playbook. Read project instructions fully. Combine applicable sections and dependencies. If unclear read all.

- 需求至審查 / Requirements through review → main-specs
- 改碼或審查 / Code changes or review → security-workflow, code-comments
- 規格或紀錄 / Specs or records → document-maintenance
- 進度或控版 / Progress or tracking → document-maintenance, project-progress, weekly-report
- 建立、接續、整理 / Setup, resume, organize → project-setup + 進度 / progress
- 週報 / Weekly → weekly-report
- 會議 / Minutes → meeting-minutes
- 資料存取 / Data access → Data Access References
- 產檔或清理 / Output or cleanup → 工作暫存位置、暫存清理與工具保護
- Preset → Recommended Playbook Preset, Preset Materialization
- 驗收 / Verification → Validation Notes
- 建檔 / Project configuration → 全文 / full file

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
進度更新及新增列依共用 `agents/project-progress.md` 的「進度表狀態與驗收」逐表檢查。專案可用獨立一行的 `<!-- playbook-progress: 相對路徑.xlsx -->` 登記每個主管進度表，供「更新 Playbook」唯讀比對。保留指定範本與例外。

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

Snapshot 需要更新時才同步 `.ai-rules/`；同一任務切換 Stage 不重建規則，`AGENTS.md` 保持不變。

## Data Access References

- 資料庫總索引：docs/data-access/README.md（已有正式入口時填入實際位置）。
- 各資料庫索引：由總入口連結；資料庫與 Context 分別記錄，不假設一對一。
- 跨資料庫流程：有涉及才記錄來源、目標、關聯鍵與交易／一致性策略。
- 資料存取任務套用 Playbook agents/data-access.md；Snapshot 使用 .ai-rules/data-access.md。
- 產生／重新產生／修改資料存取程式時，同步相關 MD；來源未確認的內容標記待確認。
- 專案物件與來源位置留在本 Project，不回填中央 Playbook，不保存帳密或完整 Connection String。

<!-- ai-developer-playbook:update-playbook -->
<!-- playbook-update:v2 -->
## Language / 語言

回覆、進度與產出支援繁體中文（zh-TW）和 English（en）。依使用者明示的語言及範圍，其次依專案指定語言，否則跟隨本次請求的主要語言。混用不明時沿用對話語言，仍不明用繁體中文。保留指定格式、指令、路徑、識別字和原始錯誤。切換語言不修改設定或授權。
Use Traditional Chinese or English as requested. “Reply in English” and「請用繁體中文」switch the conversation until changed unless limited to one response or deliverable. Translate explanations, keeping literal commands and evidence intact.
英文維護請求不分大小寫，等同以下中文指令。詢問用法或引用指令只說明，不執行。兩種 Check 均唯讀。
Check Playbook = 檢查 Playbook、Check weekly report format = 檢查週報格式、Update Playbook = 更新 Playbook、Repair Playbook = 修復 Playbook、Configure Playbook project roots = 設定 Playbook 專案目錄、Switch to shared Playbook = 切換為共用 Playbook。

## 更新 Playbook

收到以上任一中英文維護請求時，優先讀取已設定共用 Playbook 的 `agents/update-playbook.md`，否則讀取本專案 `.agents/AI-Developer-Playbook/agents/update-playbook.md`。此維護入口不從 Snapshot 載入。僅檢查時不可修改檔案。
<!-- /ai-developer-playbook:update-playbook -->
