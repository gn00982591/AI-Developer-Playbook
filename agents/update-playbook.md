## 維護指令語言 / Maintenance language

> **查閱導引**　先辨識維護指令並核對文末授權保護。唯讀檢查查「維護指令 v2」「執行與判讀」及適用的差異與舊版條件。更新須讀完整更新流程，含技能同步、復原與驗收。

回覆、進度與產出支援繁體中文（zh-TW）和 English（en）。依使用者明示的語言及範圍，其次依專案指定語言，否則跟隨本次請求的主要語言。混用不明時沿用對話語言，仍不明用繁體中文。保留指定格式、指令、路徑、識別字和原始錯誤。切換語言不修改設定或授權。
Use Traditional Chinese or English as requested. “Reply in English” and「請用繁體中文」switch the conversation until changed unless limited to one response or deliverable. Translate explanations, keeping literal commands and evidence intact.
英文維護請求不分大小寫，等同以下中文指令。詢問用法或引用指令只說明，不執行。兩種 Check 均唯讀。
Check Playbook = 檢查 Playbook、Check weekly report format = 檢查週報格式、Update Playbook = 更新 Playbook、Repair Playbook = 修復 Playbook、Configure Playbook project roots = 設定 Playbook 專案目錄、Switch to shared Playbook = 切換為共用 Playbook。

## 更新 Playbook

使用者下達「更新 Playbook」時執行以下流程。詢問用法時只需說明。

1. 遵循本次指定的版本與範圍。預設更新已設定的本機共用安裝，沒有共用設定時僅處理目前專案未鎖版的 `.agents/AI-Developer-Playbook/`。保留指定來源、版本、Preset、自訂規則與 Snapshot。目標不明時先詢問。
2. 確認 Git、儲存庫根目錄、origin 指向 github.com/gn00982591/AI-Developer-Playbook、分支、HEAD、版本和工作目錄。從 GitHub Releases 找最新正式版，核對遠端標籤與實際提交。來源異常、無正式版或無法核實時停止並回報。
3. 已在目標提交時略過快轉，共用安裝仍須執行下方完整更新流程。否則只在乾淨且可快轉的正常追蹤分支取得並核實標籤後，以 git merge --ff-only 快轉至該提交。遇本機修改、分歧、超前或權限問題時保留現況，說明阻礙。不可重設或降版。
4. 核對 HEAD、工作目錄及 templates/AGENTS.md，依前後提交差異讀取異動規則，確認移除或改名的影響。回報前後版本、提交、Release 連結與驗證結果。
5. 即使共用版本已是最新，也要唯讀檢查專案規則。優先使用本機指定的專案根目錄，未指定時從目前工作區辨識專案。若無法確認範圍，列出已檢查範圍並詢問缺少的根目錄，不掃描整台電腦，跳過 .ai-output/。依各專案 AGENTS.md 與實際載入順序，比對生效規則與正式版對應內容，包含指定版本、.ai-rules/ Snapshot 和自訂覆寫。優先檢查本次異動及週報格式，已是最新版時仍檢查既有差異。
   - 涉及 SQL／BPCS 時，依[維護者建議第 18 項](../docs/security/SQL_Manual_Execution.md#維護者建議)唯讀核對實際載入規則與流程連結。缺少第 15～17 項環境證據時列為待確認，不連線試寫或變更權限。 逐一核對同一適用版本的分流、本機隔離測試與部署文件（`SQL_Manual_Execution.md`、`Local_Database_Testing.md`、`套件建置與部署.md`），並從 Apply、Verify 和 SQL 入口檢查實際載入來源。版本不一致且未能核實相容性時，停用受影響的例外，列明缺漏，不覆寫專案。
6. 分開回報共用版本驗證與各專案檢查結果。列出掃描範圍、規則來源、檔案差異、週報格式是否生效及判斷依據。無法驗證時標示待確認。對未生效項目列出衝突、建議同步檔案及可直接使用的同步與驗證提示詞。未另獲授權不得修改專案設定或 Snapshot。

### 執行與判讀

- 共用安裝在 Windows 執行其 tools/update-playbook.ps1。它依正式版快轉、維護全域入口並列出檢查結果。其他安裝依上列流程操作。更新後重讀新版中央規則，勿遞迴執行更新。共用安裝僅檢查時執行 tools/update-playbook.ps1 -Check，獨立安裝唯讀執行第 2、4～6 步及 tools/check-deployment.ps1。
- 共用安裝使用同層 project-roots.json 記錄的根目錄。檢查工具列出候選差異，並不解析自然語言。逐一讀取專案 AGENTS.md、Preset、Snapshot 和自訂引用，確認週報實際選用的檔案及格式。無入口、未涵蓋或來源不明時列為待確認。專案安裝與共用安裝並存時分開比對。
- 全域入口不取代專案設定。既有專案只在使用者要求安裝或升級該專案時執行 install-project.ps1。單純更新共用版本不寫入專案。

### 維護指令 v2

- 「檢查 Playbook」及「檢查週報格式」只讀。先確認目前版本是否等於正式版。比對結果是相對本機基準，離線、未達正式版、入口衝突或來源不明時不得宣稱正式版已生效。核對實際專案及上層指示、指定來源及週報格式後分列已生效、未生效、自訂保留、不適用、待確認。對已知 Preset 逐專案執行 tools/check-deployment.ps1 -ProjectRoot 專案路徑 -Preset 名稱 -Summary，使用共用入口時加 -SharedActive。無法辨識 Preset 時說明缺檔檢查範圍。
- 「設定 Playbook 專案目錄」使用共用 tools/update-playbook.ps1 -Configure -ProjectRoot 路徑陣列，保留未要求移除的既有根目錄。舊全域規則若列出專案根目錄，首次安裝或遷移時將其帶入 -ProjectRoot。
- 「修復 Playbook」先執行 -Check，僅修復入口時用 tools/register-shared.ps1 -CodexHome 實際設定目錄。保留使用者設定，遇衝突先呈現差異，不自行重設 Git。
- 「切換為共用 Playbook」只對指定專案執行共用 tools/install-project.ps1 -UseShared -ProjectPath 專案路徑。重讀專案入口及 Snapshot，核對來源。自訂內容衝突時停止，列出需要合併的條文。

### 舊版共用入口與跨工作區

- 升級預演執行候選版 tools/install-shared.ps1 -DryRun。專案入口另以 tools/install-project.ps1 -MigrateEntry -DryRun -ProjectPath 指定路徑預演。不得將預演當成修改授權。
- 既有 shared-playbook:v1 或 v2 保留專案本文及外部模組優先順序。勿以 -UseShared 取代自訂專案。管理與開發工作區分列，舊目錄、歷史提交及入口對固定版本的說明不等於鎖版。遇其他版本指示仍須讀取上下文。
- 專案週報例外僅適用明確指定的交付類型。一般週報、專案自訂簡報及完整範本分開驗證。依管理區塊核對相對模組與 Skills 的 SKILL.md、artifact-template.json、reference；缺少時列出來源與處理人，不得以共用模組冒充。同步專案僅核對明確指定且可用的本機入口，不強制下載。

### 復原優先順序

- 先讀取 -Check 的 Pending。若有未完成更新，先依 docs/Installation.md 核對原目標、現有檔案、備份及失敗階段，重跑原命令。不要同時改動掃描範圍，也不要重設 Git。檢查與預演只回報，不自行續跑。
- project-roots.json 為匯入後唯一掃描設定。預設新增，明確取代時才用 -Configure -ReplaceRoots。獨立安裝不得重新加入已切換為共用的入口。
- 同步入口只讀必要規則。跨專案引用限經核准的單一檔案，以 -AllowedModule 傳入。依本機暫存政策指定 PLAYBOOK_WORK_ROOT。一般、自訂及完整範本三種週報分列版本、檔案、預期來源、實際驗證與待確認項目。不得把 Expected 當作已確認。

### 更新結果驗收

- 共用安裝執行 pb-update 時，即使同版也須同步、補裝並逐項驗證 Codex 與 Claude Code 官方技能。保留自訂內容，分列兩端差異，驗證不全不得宣告成功。 依 Registration.Clients.Expected、Before、After 列出兩端每項技能的狀態與原因。Installed 表示所有必要檔案相符，Missing 表示缺檔，Different 表示受管內容不同，Custom 表示保留自訂，Unverified 表示無法驗證。預查失敗時 After 為空，未執行技能寫入。缺檔和內容不同可同時發生，分列 MissingFiles 與 DifferentFiles。僅檢查時不得執行同步。
- For shared pb-update runs, sync, repair and verify each official Codex and Claude Code skill even on the same release. Preserve custom content, report differences per client and never claim success without complete verification. Use Registration.Clients.Expected, Before and After to list each client's skills with status and reason. Installed means all required files match, Missing indicates absent files, Different means managed content differs, Custom preserves edits and Unverified means inspection failed. Failed preflight leaves After null and writes no skills. Report MissingFiles and DifferentFiles separately even if both affect one skill. Never sync during checks.
- 分列 Repository、共用入口、Codex 與 Claude Code 驗證、淘汰備份與保留項目。舊版首次升級查主控台輸出。缺任何必要驗證不得宣稱全部成功。只有正式更新可補裝與移出已驗證的淘汰技能。
- Report repository, shared rules, each client's verification, retired backups and preserved items separately. For older runners check console output. Never claim full success without all required evidence. Only actual installation or update may repair or retire managed skills.

- ScopeConflict 非空時保留 AGENTS.md 與 JSON。列出只在舊設定出現的路徑，確認應保留的目錄後依 docs/Installation.md 增補，再驗證及更新。不得擅自刪除或擴大掃描範圍。
- 復原後分別說明 RecoveryStatus、TargetVersion、LatestRelease、VersionStatus。FollowUp 表示會繼續一輪更新，採最後一輪的結果。若查不到最新版本，回報 Unknown。
- 分開回報 UpdateStatus、ScanCoverage、DeploymentStatus 及實際交付驗收。Pending、Different、Expected 合計應等於 Projects。不要把預期生效或已讀完範圍寫成已驗證生效。

### 進度表差異

每次更新、已是最新版或只檢查時，列出 ProgressTemplate 與各專案 ProgressStatus、ProgressWorkbooks。以共用「進度表狀態與驗收」為基準，列明檔案、受影響工作表、實際及預期範圍、Issues 和處置建議。ProgressDifferences 與 ProgressUnverified 分別統計差異及未核實的工作簿，不併入週報差異。NotDeclared 表示未辨識登記。更新版本成功不等於所有進度表符合規則。

對照專案明定的格式與例外。缺少、外部或無法安全讀取者標待確認，提供明確主檔路徑後依[唯讀檢查說明](../docs/Installation.md#進度表唯讀檢查)處理。不得在更新時建立、覆寫、修復或另存使用者的 Excel。

先看各工作簿的 Sheets、SkippedSheets 和 ProgressSheets 統計。核對 ApprovedCustom 的專案核准來源，不用共用預設值覆蓋已核准的例外。部分工作表未辨識、超限、鎖定或無權限時，保留其他表的差異，逐檔列原因與下一步。同步目錄不遞迴。入口 AGENTS.md 只有一個明確主檔宣告（例如 `<!-- playbook-progress: main.xlsx -->`）時，自動接續唯讀驗證該相對路徑。須已釘選、無召回風險且通過路徑檢查。一般連結、程式碼範例、重複或不完整宣告不自動開啟。
Do not recurse into synced folders. Automatically audit only a unique explicit AGENTS.md declaration such as `<!-- playbook-progress: main.xlsx -->` using a pinned, safe relative path without recall risk. Never open ordinary links, code examples, duplicate or malformed declarations automatically.

- 在指定根目錄內辨識 `Use the global shared Playbook templates/AGENTS.md.` 及標準共用入口。無本層入口時追溯最近上層，遇自訂或鎖版規則保留待查。重疊根目錄先查上層，重複或不完整的共用區塊不得判定通過。以 EntryOrigin 和 EntryPath 核對來源。
- Within each configured root, recognize `Use the global shared Playbook templates/AGENTS.md.` and standard shared entries. Without a local entry, inspect the nearest ancestor. Keep custom or pinned parents pending. Visit enclosing roots first and flag duplicate or incomplete shared blocks. Check EntryOrigin and EntryPath.
- 入口首行 `<!-- playbook-status: moved -->` 或 `<!-- playbook-status: closed -->` 代表已搬移或結案。遞迴略過 backup、backups、備份、output、outputs、輸出及 .ai-output。查 IgnoredItems，禁止從路徑消失推定已搬移。
- A leading `<!-- playbook-status: moved -->` or `<!-- playbook-status: closed -->` marks moved or closed projects. Skip backup, backups, 備份, output, outputs, 輸出 and .ai-output during discovery. Inspect IgnoredItems. Never infer relocation from a missing path.
- 查 Findings、FindingCounts 及 ScanFailures。RuleMismatch 核對規則，ToolUnresolved 查判讀原因，FileUnavailable 查檔案可用性，ScopeLimited 確認範圍。保留原始 Review 與逐檔原因。
- Inspect Findings, FindingCounts and ScanFailures. Check rules for RuleMismatch, parsing details for ToolUnresolved, access for FileUnavailable and scope for ScopeLimited. Retain Review and per-file reasons.

## 專案授權承接與全域保護

縮減全域條款前，逐專案對照已提交版本、工作副本、實際載入的固定版或 Snapshot。記錄核准來源、適用環境、事件、版本、身分、開關、變更白名單、保留門檻、重試限制及失效條件。本機未提交內容不得推定為團隊授權。既有合規流程依原核准範圍繼續。缺少承接依據時保留原限制，只停用缺乏依據的例外，不自動改寫專案。

安裝、更新、修復和中斷續作前後比對全域入口外的安全條款及專案覆寫。只接受已知的入口與掃描範圍遷移。差異不明時保留原檔和備份，停止切換，人工比對後再驗證。入口修復不能代替安全條款復原。手動復原前核對備份來源和當前版本，保留新編輯，復原後重新檢查入口、授權與限制。
