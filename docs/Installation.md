# Installation

> **AI 查閱導引**　共用安裝查「共用技能」與「Windows 共用安裝」，遷移、掃描、續跑及修復見其子節。專案獨立安裝查第 1、2 節，專案設定及驗證查第 4–7 節，OpenSpec 查第 3 節。Excel 檢查直接查「進度表唯讀檢查」。
## 共用技能 / Shared skills

Windows 共用安裝與「更新 Playbook」會從 [skill-commands.json](../tools/skill-commands.json) 同步下列指令。僅手動呼叫，檢查與預演不寫入。重開對話後可用唯讀的 `$pb-pending` 或 `/pb-pending` 檢查待決事項。
Windows shared installation and “Update Playbook” sync these explicit-only skills. Check and DryRun do not write. Start a fresh session and use the read-only pending command to list decisions.

| Codex | Claude Code | 繁體中文 / English |
|---|---|---|
| `$pb-update` | `/pb-update` | 更新 Playbook / Update Playbook |
| `$pb-progress` | `/pb-progress` | 更新進度 / Update progress |
| `$pb-resume` | `/pb-resume` | 接續專案 / Resume project |
| `$pb-new` | `/pb-new` | 建立維運、開發、新需求或子專案與任務清單 / Start a maintenance, development, requirement or subsystem project with tasks |
| `$pb-resume-all` | `/pb-resume-all` | 依序完成所有已授權任務，略過受阻項並彙報 / Complete all authorized tasks without per-task prompts and report blockers |
| `$pb-pending` | `/pb-pending` | 待確認事項 / List pending decisions |
| `$pb-test` | `/pb-test` | 手動驗證清單 / Manual test checklist |
| `$pb-finish` | `/pb-finish` | 手動驗證完成，執行 sync → archive → commit / Manual verification passed. Run sync → archive → commit |
| `$pb-weekly` | `/pb-weekly` | 英文支援週報 / English support report |
| `$pb-issue` | `/pb-issue` | 英文問題摘要 / English issue summary |

Codex 顯示名稱 / Codex display names

- `$pb-finish` — pb 手動驗證到提交 / From manual verification to commit
- `$pb-issue` — pb 問題與解決方案 / Issue and solution
- `$pb-progress` — pd 更新Excel與MD / Update Excel and Markdown
- `$pb-weekly` — pb 產生週報(en) / Generate weekly report (EN)
- `$pb-test` — pb 產生手動測試清單 / Generate manual test checklist

自 v1.0 起，即使版本相同，正式更新也會補裝缺檔，逐檔回讀兩套技能。查看 `logs/last-update.json` 的 `RepositoryStatus`、`Registration.SharedRules`、`Registration.Skills` 及 `Registration.Clients`。從舊版首次升級時以主控台驗證輸出為準。必要步驟失敗時修正列出的問題，重跑「更新 Playbook」。檢查與預演不寫入。
From v1.0, updates repair missing files and read back both clients even on the same version. Check the repository, shared rules, skills and client fields above in the log. For the first upgrade from an older runner use console verification. Resolve required failures and rerun “Update Playbook”. Check and DryRun stay read-only.

僅將可驗證且未修改的 `pb-query`、`pb-dms` 移至各自設定目錄的 `disabled-skills/<名稱>.<GUID>`。自訂或不明副本留在原處。復原時關閉客戶端，確認原路徑不存在，再將紀錄中的備份資料夾移回 `skills/<名稱>`，重開並核對指令。
Only verified, unmodified retired skills move to each client's `disabled-skills/<name>.<GUID>`. Custom or unknown copies stay in place. To restore, close the client, verify the original path is absent, move the logged backup back to `skills/<name>`, reopen and check the command.

預設位置為 `~/.codex/skills` 和 `~/.claude/skills`，沿用 Codex 安裝設定與 CLAUDE_CONFIG_DIR。僅接管完全相符的初版 Codex 檔案。衝突時先將提示的自訂技能資料夾移到技能目錄外保存，再重跑更新。復原時關閉用戶端，將新技能資料夾移出，放回原資料夾，或以輸出列出的 .bak 還原對應檔案。重新開啟後核對指令及內容。
Defaults are `~/.codex/skills` and `~/.claude/skills`, respecting the Codex installation settings and CLAUDE_CONFIG_DIR. Only exact original Codex files are adopted. On conflict preserve the named custom folder outside skills before retrying. To undo, close clients, move the new folders out and restore original folders or the corresponding reported .bak files. Reopen and verify commands and contents.

## Windows 共用安裝

從包含本功能的正式 Release 解壓後，在其根目錄執行以下命令。請將範例路徑換成實際專案父目錄。

```powershell
& .\tools\install-shared.ps1 -ProjectRoot 'D:\Projects','E:\Work'
```

安裝至目前使用者 LocalApplicationData 下的 AI-Developer-Playbook/repository。以 GitHub 最新正式標籤建立 playbook-release 分支。重跑可重新指定掃描範圍，未指定沿用同層 project-roots.json，無設定時使用目前工作區。Codex 使用 CODEX_HOME 或預設 ~/.codex，安裝器備份既有 AGENTS.md，只維護 playbook-shared 標記區塊。既有手寫規則有衝突時請先整合。重新開啟對話後說「更新 Playbook」或唯讀的「檢查 Playbook」。

專案獨立安裝仍可按下方流程操作。v0.81 原始更新區塊在重跑專案安裝時轉為中央引用，自訂內容保留。共用更新不覆寫專案。檢查報告的 Missing 表示該層沒有檔案，Different 表示內容不同，實際採用來源須依 [中央更新規則](../agents/update-playbook.md) 核對。

### 遷移前先預演

在候選版本的根目錄執行下列預演。共用預演使用目前檔案作為候選基準，列出本機 HEAD、入口變動、舊工具、排程狀態及掃描結果，不連線取得正式版、不執行快轉、不寫設定或紀錄。是否可以快轉仍須以正式更新前的版本檢查為準。

```powershell
& .\tools\install-shared.ps1 -DryRun -ProjectRoot 'D:\Work','E:\Sync\SelectedProject'
& .\tools\install-project.ps1 -MigrateEntry -DryRun -ProjectPath 'D:\Work\Example'
```

- 尚無 project-roots.json 時，辨識全域 AGENTS.md 的「本機指定的專案根目錄為 D:\Projects。」格式。首次安裝會合併傳入的目錄並去重。確定納入所有必要專案後才安裝。成功匯入後，標準舊文字改為引用 project-roots.json。-Configure 預設新增並去重，只有明確指定 -ReplaceRoots 才完整取代。
- 舊 shared-playbook:v1 可繼續使用。僅在明確授權遷移指定專案後，第二條命令才可移除 -DryRun。備份後僅更新唯一完整的管理區塊，保留原來的相對路徑及例外，不取代專案本文。同步專案請先確認同磁碟的非同步備份位置，詳見下方復原說明。
- 明確指定已釘選且可離線讀取的同步專案根目錄。僅在該層辨識專案並讀取必要的本地規則及引用，不巡覽子專案。連結、離線或須下載的入口應標記待確認。不要以整個同步磁碟為範圍。
- Bridge 表示入口版本，Workspace 區分開發與管理。HistoricalReference 和 LegacyPath 是檢查線索。CustomRetained 保留專案自訂週報，仍要按任務判讀適用範圍。Dependencies 列出箭頭對應的相對模組及 artifact-template 系列 Skill。Present 僅代表檔案存在且有內容，不保證格式或權限完整。
- LegacyRunner、LegacySchedule 只做偵測。ReviewEnabled 需核對既有排程，Unknown 表示無法查證。工具不會啟停或刪除排程。

### 共用安裝驗收與維護

1. 新電腦先安裝 Git（需支援 git switch），使用 Windows PowerShell 5.1 或 PowerShell 7。選擇共用安裝後，不需要再執行下方獨立安裝。對沒有 AGENTS.md 的新專案，v2 全域入口會指向共用範本。請在新對話詢問「本專案週報及進度規則從哪裡載入？」確認實際路徑。
2. 舊電腦從新版解壓目錄執行相同安裝命令。沿用既有乾淨 main 或 playbook-release，保留原本指定的專案父目錄。舊全域六點標準條文或舊版受管入口會備份並遷移。手寫衝突或不完整標記會阻擋註冊，請比對錯誤中的檔案，保留個人條文並確認唯一維護入口。專案獨立入口另以 install-project.ps1 更新。
3. 共用安裝完成後，以下命令都從共用 repository 根目錄執行。日常更新只允許快轉。檢查不寫紀錄，無法連線時仍會顯示本機檢查結果。請核對 RemoteError、Current、ValidCheckout、Dirty、Missing、GlobalEntry 與 EntryError。即使 Current 為真，也要檢查部署報告。

```powershell
& .\tools\update-playbook.ps1 -Check
& .\tools\update-playbook.ps1
# 新增掃描根目錄，僅在明確移除舊範圍時加上 -ReplaceRoots
& .\tools\update-playbook.ps1 -Configure -ProjectRoot 'D:\Projects','E:\Work'
# 只在確認該專案使用此 Preset 時檢查應有檔案
& .\tools\check-deployment.ps1 -ProjectRoot 'D:\Projects\A' -Preset bug-fix -SharedActive -Summary
# 僅在已指定切換此專案時使用
& .\tools\install-project.ps1 -ProjectPath 'D:\Projects\A' -UseShared
```

切換只接受沒有入口或符合標準範本的專案，保留本機副本及 Snapshot。手寫或鎖版規則需先人工確認。入口已為 shared:v2 時可重跑。一般本機檔案的備份位於原檔旁。復原時先比對備份與目前內容，確認後再還原指定檔案。

### 舊設定與 JSON 同時存在

先用 `-DryRun` 或 `-Check` 查看 ScopeConflict。若舊全域 AGENTS.md 列出的根目錄不在既有 project-roots.json，更新與直接註冊均停止，兩份設定保持原樣。確認舊目錄仍應保留時，在共用安裝根目錄執行 `& .\tools\update-playbook.ps1 -Configure -ProjectRoot 'D:\Projects'`，將範例替換為要保留的實際路徑。重新檢查 ScopeConflict 為空且 Scope 涵蓋所有必要目錄後再更新。若舊路徑確定已停用，由設定維護者保留備份後只移除對應的舊宣告，再檢查。不要以空清單或重設 Git 消除衝突。

### 中斷後安全續跑

寫入操作以 Windows 使用者為單位互斥。另一個更新進行時請等它完成，不要手動刪除狀態檔。唯讀檢查與預演不取得寫入鎖。首次安裝先在獨立目錄確認必要檔案，失敗時保留安裝紀錄中的 Staging 路徑，修正來源後可重跑。

1. 先使用 -Check 查看 Pending 與目前 HEAD，檢查共用 repository 同層的 update-state.json 和 logs/last-update.json。Verified、Scope、Register、Audit 表示最近的檢查點。Complete 表示更新步驟執行完畢，另查 Coverage 是否為 Partial。
2. 解決檔案鎖定或權限問題後重跑原安裝或更新命令。程式重新核實原標籤與目標提交，核對工作樹、掃描設定及入口後重跑可重複的步驟。原始提交、已完成快轉的提交以外的 HEAD 會阻擋復原。復原後再次核對最新正式標籤與提交。若原目標已落後，先保存復原結果，再自動接續一次完整更新。兩次結果分別寫入歷史，以最後一輪判斷目前版本。若無法確認最新版本，保留復原結果並標示 Unknown，連線恢復後再更新。不得重設 Git 或刪除復原紀錄強行略過衝突。
3. 若掃描設定被外部編輯，保留兩份內容並比對 Roots 與目前的 project-roots.json。由維護者確認後還原原本的設定檔再續跑，完成後以 -Configure 補入經確認的變更。備份位置記於 Backups。舊版缺少工具時可從已核實的新版安裝包執行。
4. 寫入先驗證暫存檔，再以同磁碟替換正式檔。同步專案使用 PLAYBOOK_WORK_ROOT 指定同磁碟、非同步的本機工作目錄，預設為 LocalApplicationData 下 AI-Developer-Playbook/work。無合適位置則停止。跨目錄替換不受同步提供者支援時請保留現況。

### 掃描與交付類型

明確指定的同步入口採 SyncedEntryOnly，不進入子專案、獨立副本或 Snapshot 子樹。存在的快照標記 Uninspected。模組引用超出專案時，僅可將已核准的單一檔案完整路徑傳給 -AllowedModule，支援路徑陣列。每次執行分別授權，目錄連結及離線父目錄會阻擋存取。

VersionStatus 代表版本，FileComparison 比對一般週報，Baseline 表示直接使用中央基準。EffectiveStatus 的 Expected 僅為預期。自訂格式見 CustomReport，完整範本見 TemplateReport 和 Dependencies。三者需按任務分別確認，檔案相同或依賴存在不代表已驗證實際交付。

### 同步上層目錄與掃描統計

明確指定已釘選的專案時，未釘選的中間目錄須通過 Windows Cloud Files 標記查驗。無法確認標記、需要召回、離線、符號連結或未釘選的同步目標仍會阻擋。無須將整個同步磁碟釘選。外部模組仍須逐檔允許。

IgnoredItems 列出正常排除的項目，與 Errors、Skipped 分開。只在遞迴搜尋時略過同一專案 .claude/skills 指向本機 .agents/skills 的 Junction。其他連結保留警告。具備 templates/AGENTS.md、agents/core.md 和 tools/apply-preset.ps1 的 Playbook 副本及其內部範本不計入業務專案。一般專案即使名為 templates 仍納入。

### 如何判讀與修復

- UpdateStatus 指本輪執行結果。RecoveryStatus、TargetVersion、LatestRelease 和 VersionStatus 分別記錄復原、原目標、最新正式標籤和版本判定。Restored 不保證已是最新版本。
- ScanCoverage 只回答有沒有讀完指定範圍。DeploymentStatus 另列 Review、Different 或 Expected。Pending、Different、Expected 為互斥的專案數，合計應等於 Projects。CustomRetained 和 Differences 是可重疊的補充統計，不要重複加總。掃描器不實際產生週報，Confirmed 固定為零，需另行驗收。舊欄位 Coverage 在待確認時保留 Partial。

- Scope 是實際範圍。未設定根目錄、空結果、無法讀取或待確認會列為 Partial。目錄以 AGENTS.md、.git、.ai-rules 或獨立副本辨識。沒有這些標記的普通資料夾不列入統計。跳過 .ai-output、套件目錄及未明確指定的連結目錄。
- Weekly 依標準入口與檔案內容判斷。Match 只表示與本機基準一致。自訂、鎖版、外部引用或上層覆寫要由 Agent 再確認。Snapshot 比對會還原正常的資安連結轉換，遞迴檢查 security。只有指定 Preset 時才檢查其應有模組是否缺少。
- 更新或設定後查閱 repository 同層 logs/last-update.json 及各次 JSON。紀錄含本機路徑，請留在本機。失敗先查看 Stage、Before、Target、Error。Git 已快轉但入口更新失敗時，解決寫入或條文衝突後重新執行安裝命令，無須重設 Git。若工作樹不乾淨、來源不符或分歧，先保留現況交由維護者處理。
- 入口遺失時，可從已核實的共用 repository 執行 tools/register-shared.ps1 -CodexHome 並指定 Codex 實際設定目錄。修復後另開對話重新檢查。

本文件只負責 **AI Developer Playbook 的安裝與導入**。

完成本文件後，再閱讀：[`docs/Usage.md`](./Usage.md)。

> 建議閱讀順序：**Installation → Usage**。

## 1. 前置條件

建議先準備：

- Git。
- 可讀取目標 Project 程式碼的 AI 工具，例如 ChatGPT / Codex / Cursor / Claude。
- 一個實際開發 Project。
- 需可執行 PowerShell，以登記專案資安流程及選用 Snapshot。

## 2. 安裝 Playbook

將 Playbook 安裝至目標專案的 `.agents/AI-Developer-Playbook/`，例如：

```text
D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook
```

以下 PowerShell 與 CMD **擇一執行**。第一次安裝使用 Clone；已有安裝則執行更新。

### PowerShell

```powershell
# 建立專案的 AI 專用資料夾；已存在時保留原有內容。
New-Item -ItemType Directory -Path "D:\WorkGit\YFYTMSWeb\.agents" -Force | Out-Null

# 將 Playbook 安裝至獨立子資料夾。
git clone https://github.com/gn00982591/AI-Developer-Playbook.git "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook"
if ($LASTEXITCODE -eq 0) { & "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook\tools\install-project.ps1" -ProjectPath "D:\WorkGit\YFYTMSWeb" }
```

後續更新：

```powershell
# 更新此專案使用的 Playbook；分支分歧或更新會覆寫本機未提交修改時停止。
git -C "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook" pull --ff-only
if ($LASTEXITCODE -eq 0) { & "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook\tools\install-project.ps1" -ProjectPath "D:\WorkGit\YFYTMSWeb" }
```

### CMD

```bat
REM 建立專案的 AI 專用資料夾；已存在時保留原有內容。
if not exist "D:\WorkGit\YFYTMSWeb\.agents" mkdir "D:\WorkGit\YFYTMSWeb\.agents"

REM 將 Playbook 安裝至獨立子資料夾。
git clone https://github.com/gn00982591/AI-Developer-Playbook.git "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook" && powershell.exe -NoProfile -File "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook\tools\install-project.ps1" -ProjectPath "D:\WorkGit\YFYTMSWeb"
```

後續更新：

```bat
REM 更新此專案使用的 Playbook；分支分歧或更新會覆寫本機未提交修改時停止。
git -C "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook" pull --ff-only && powershell.exe -NoProfile -File "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook\tools\install-project.ps1" -ProjectPath "D:\WorkGit\YFYTMSWeb"
```

Playbook 保持獨立 Git Repository。若不將它納入業務專案控版，在目標專案既有的 `.gitignore` 補上（不要覆蓋既有內容）：

```gitignore
# Playbook 由自身 Repository 管理。
.agents/AI-Developer-Playbook/
```

在已安裝的專案中對 Agent 說「更新 Playbook」，即可更新至 GitHub 最新正式版並唯讀檢查 Snapshot、週報格式及自訂規則。已有共用安裝設定時優先更新共用副本，否則只更新本專案未鎖版的安裝。未設定掃描根目錄時只檢查目前工作區。同步 Snapshot 需另行授權。

新安裝與舊版首次升級請完整執行上方流程，包含 `install-project.ps1`。確認專案 `AGENTS.md` 有一個 `<!-- ai-developer-playbook:update-playbook -->` 入口，在重新載入規則後使用。單獨 git pull 不會補登入口。上方指令跟隨分支，若分支超前正式版，更新指令會保留現況並回報。此入口只適用於載入該專案規則的 Agent，不會改寫電腦全域設定。

Clone 或更新成功後，`install-project.ps1` 會在專案 `AGENTS.md` 登記開發資安、程式註解、規格與工作紀錄、專案進度、專案設定、週報與會議紀錄的入口。新專案以範本建立，既有專案保留原文並補登缺少的入口。舊版範本或下方範例已載入的進度、週報及會議紀錄規則可直接沿用。程式開發任務依[資安索引](security/README.md)載入適用主題。

首次安裝與更新只處理 Playbook 及其規則入口。`.ai-output/` 屬於執行任務時的產物目錄，安裝及更新都跳過：不建立、不掃描、不搬移、不清理。需要保存一次性成果時，依[專案進度規則](../agents/project-progress.md#專案建立與資料歸類)處理。

## 3. 按需引導安裝 OpenSpec（正式變更才需要）

Playbook 採規則引用（Adopt），**不附帶 OpenSpec CLI，也不因 Clone 或載入 Playbook 而自動安裝**。只有 Requirement Router 選到 OpenSpec 的正式變更任務，才啟動以下引導；Spec Kit、Lightweight 或純分析任務不強制安裝。

1. **確認環境：**在目標 Project 確認 `openspec --version` 可執行，並檢查專案是否已完成 OpenSpec 初始化、所需的 Agent Skills / Commands 是否存在；CLI 已安裝不代表該 Project 已初始化。
2. **已可用：**直接引用 OpenSpec 原生工作流程，沿用既有 `openspec/` 產物；不要重裝、重跑初始化或覆蓋原有設定。
3. **CLI 未安裝：**先提供官方文件、環境前置條件及安裝指令；由使用者確認並授權後才執行安裝。若無安裝權限，回報阻礙與待辦，不將 Playbook Stage 假裝成原生指令。
4. **CLI 已安裝但 Project 未初始化：**先檢查既有檔案與版本／設定，再取得確認，才於目標 Project 執行 `openspec init`。已有正式規格或設定時，避免覆寫。
5. **完成後驗證：**核對 CLI 版本、Project 內的 `openspec/`、平台實際生成的 Skills / Commands 與必要設定，成功後才進入原生工作流程；失敗明列未完成項目。
6. **版本升級：**不是初次安裝的一部分；升級及 `openspec update` 須另外評估相容性並獲得確認。

官方 Quick Start（執行時仍應以最新官方文件為準）：

```powershell
# 需先有 Node.js 20.19.0 或更高版本及 npm。
node --version
npm --version

# CLI 尚未安裝且取得授權後執行。
npm install -g @fission-ai/openspec@latest

# 核對版本。
openspec --version

# 切換至實際業務專案根目錄後，經確認才初始化。
cd D:\WorkGit\YFYTMSWeb
openspec init
```

- 官方安裝來源：[OpenSpec Installation](https://openspec.dev/docs/installation)、[OpenSpec GitHub](https://github.com/Fission-AI/OpenSpec)。
- Windows PowerShell / CMD 可按官方 npm 安裝方式操作；macOS / Linux 亦可依官方說明使用 Homebrew。
- Playbook 與 OpenSpec 分開控版，`git pull` 更新 Playbook **不會**安裝或升級 OpenSpec。
- Runtime 決策細節見 [OPSX Workflow](OPSX_Workflow.md)。

## 4. 實際 Project 的基本結構

下列範例使用位於 Project 根目錄的 `.agents/` 安裝 Playbook，並由 Playbook 自身的 Git repository 管理共用規則與版本。安裝腳本會核對 `.agents/AI-Developer-Playbook/`。整理專案階段資料夾時保留此安裝位置，以便後續更新與重跑安裝。

```text
YFYTMSWeb/
├─ AGENTS.md
├─ .agents/
│  └─ AI-Developer-Playbook/  # 獨立的規則母庫 Repository
│     ├─ agents/
│     ├─ presets/
│     ├─ docs/
│     ├─ templates/
│     └─ tools/
├─ .ai-rules/               # 可選：Snapshot / Registry / 本地規則
└─ 原有程式碼
```

原則：

```text
Playbook = 共用規則母庫
AGENTS.md = Project 固定規則
.ai-rules = 可選的本地規則 / Snapshot
```

## 5. 建立 Project `AGENTS.md`

安裝或更新後，在目標 Project 的 `AGENTS.md` 登記正式範本的用途和可開啟路徑、已確認的資料夾結構或流程入口，以及內容範圍。既有專案重新執行安裝會補登專案設定入口。只有中央 Playbook 更新時，請在目標專案依第 2 節執行更新與安裝腳本，讓舊版專案也取得入口。

- 多專案控管根目錄按個別專案分目錄。專案內按已確認的流程及用途分階段，並從各自的專案入口選用範本。
- 選用範本時先查本次指定，再查子專案與適用的共用設定。從已安裝的 [專案進度規則](../agents/project-progress.md#專案建立與資料歸類)確認細節，舊版 Snapshot 也使用此入口。已指定的範本無法讀取時，記錄缺口。
- `Include only support-related content.` 表示當次交付限於該支援案的內容。依支援流程及現有資料建立需要的子目錄。

若 Project 已經有 `AGENTS.md`，不要覆蓋，直接沿用並補充必要規則。

若尚未建立，可參考：

```text
.agents/AI-Developer-Playbook/templates/AGENTS.md
```

Project `AGENTS.md` 建議保存長期有效資訊：

- Tech Stack。
- Build / Test 指令。
- Folder / Architecture Notes。
- Database Rules。
- Business Constraints。
- Project-specific Rules。

不要把每一次任務的臨時需求一直塞進 `AGENTS.md`。

在根目錄 `AGENTS.md` 記錄 Playbook 入口，例如：

```markdown
## Playbook 規則入口

- Playbook 位於 `.agents/AI-Developer-Playbook/`。
- 先讀本專案根目錄 `AGENTS.md`，再依本次 Preset / Stage 讀取 Playbook 的對應規則。
- `presets/` 與 `agents/` 均相對於 Playbook 根目錄。
- 使用 Snapshot 模式時，優先讀取 `.ai-rules/` 中本次所需規則。
- 按需讀取，不掃描或載入整份 Playbook。
- 管理與開發 Agent 整理規格或歷程時共用 `agents/core.md` 的「規格拆檔與工作紀錄」，回填進度時共用下列進度規則。舊快照缺少所需條文時從已安裝的 Playbook 補讀。
- 主規格索引預設為專案根目錄的 `main-specs/README.md`。已有等效索引時，在此填寫實際路徑。沿索引核對受影響條文、必要相依與驗收，詳見 [主規格流程](.agents/AI-Developer-Playbook/docs/Main_Spec_Workflow.md)。
- 建立、接續專案、專案控版、整理專案資料夾或更新進度時，載入 `agents/project-progress.md`；Snapshot 無同名檔時從 Playbook 補讀。
- 產出週報時載入 `agents/weekly-report.md`，若也更新進度，同時載入 `agents/project-progress.md`。Snapshot 缺少所需的同名規則時從 Playbook 補讀。
- 整理會議紀錄時載入 `agents/meeting-minutes.md`，依六大分類整理並檢查 PDF。
```

放進 `.agents/` 不代表 AI 會自動載入全部內容；由 Project `AGENTS.md` 指向規則入口。

建立或整理專案時，AI 先依[專案進度與追蹤表規則](../agents/project-progress.md#專案建立與資料歸類)判定專案類型、工作線與目前階段，再依交辦內容建立目錄、歸類既有資料及更新索引。階段資料夾與全案追蹤表放在專案根目錄，各階段內依實際用途新增子資料夾。

### 程式註解規範

安裝或更新時，`install-project.ps1` 會在專案根目錄的 `AGENTS.md` 登記程式註解入口。沿用專案既有規範，未指定時使用 [Playbook 通用流程](../agents/code-comments.md)。從目標專案確認採用的規範可讀。既有專案重跑安裝時保留原有規則。

## 6. `.ai-rules/` 是否需要安裝

### 一般日常使用

新的 Stage / Skill Runtime 模型 **不要求每次任務都重建 `.ai-rules/`**。

開始主任務後，可直接在同一 Context 中呼叫：

```text
Stage: explore
Stage: propose
Stage: apply
Stage: verify
Stage: review
```

因此日常切換 Stage 不需要重新執行 PowerShell。

### Snapshot 相容模式

以下情況才建議使用 `.ai-rules/` Snapshot：

- 舊 Project 已經採用 `.ai-rules/`。
- 要固定某一組 Preset 規則。
- 要測試 Preset 實際包含哪些 Rule Module。
- 特殊離線或固定規則快照需求。

可執行：

#### PowerShell 執行

```powershell
# 將指定 Preset 規則同步到專案根目錄的 .ai-rules/。
& "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook\tools\apply-preset.ps1" -Preset "bug-fix" -ProjectPath "D:\WorkGit\YFYTMSWeb"
```

#### CMD 呼叫 PowerShell

```bat
REM 從 CMD 呼叫 PowerShell 腳本，將規則同步到專案根目錄。
powershell.exe -NoProfile -File "D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook\tools\apply-preset.ps1" -Preset "bug-fix" -ProjectPath "D:\WorkGit\YFYTMSWeb"
```

CMD 範例在 Git 成功後呼叫 PowerShell 登記資安入口。Snapshot 腳本會一併同步 `.ai-rules/security/`，並遵循電腦既有的執行原則。`ProjectPath` 必須指向業務專案根目錄，不能指向 `.agents` 或 Playbook。

`apply-preset.ps1` 會先建好並核對新快照，再替換 `.ai-rules/`。同一任務切換 Stage 時保留快照，缺少模組則從已安裝的 Playbook 補讀。

## 7. 驗證安裝

涉及 SQL／BPCS 時，依[維護者建議第 18 項](security/SQL_Manual_Execution.md#維護者建議)核對生效規則。Snapshot 另確認 `.ai-rules/security/SQL_Manual_Execution.md` 可由載入的規則開啟。分開記錄文件安裝結果與第 15～17 項環境證據。 逐一核對同一適用版本的分流、本機隔離測試與部署文件（`SQL_Manual_Execution.md`、`Local_Database_Testing.md`、`套件建置與部署.md`），並從 Apply、Verify 和 SQL 入口檢查實際載入來源。版本不一致且未能核實相容性時，停用受影響的例外，列明缺漏，不覆寫專案。

完成後至少確認：

```text
[ ] .agents/AI-Developer-Playbook/ 可以正常讀取
[ ] 實際 Project 有 AGENTS.md，且已記錄 Playbook 與開發資安入口
[ ] Project AGENTS.md 已登記專案設定入口，並可開啟已指定的正式範本及資料夾結構
[ ] AI 可以讀取 Project 程式碼
[ ] 已理解 .ai-rules/ 為可選 Snapshot
[ ] 不會用 PowerShell 來切換每一個 Stage
```

若需要測試 Snapshot 模式，可再確認：

```text
[ ] tools/apply-preset.ps1 可執行
[ ] 指定 Preset 能產生 .ai-rules/ 與 .ai-rules/security/README.md
```

## 8. 下一步

安裝完成後，不要繼續在本文件找 Runtime 操作方式。

請接著閱讀：

**[`docs/Usage.md`](./Usage.md)**

其中會說明：

- Preset 怎麼啟動。
- Stage / Skill 怎麼直接呼叫。
- 多個 Stage 怎麼串接。
- System Design 與 Diagram Profile 怎麼使用。
- Bug Fix / New Feature / SQL / Review 的實際範例。

## 進度表唯讀檢查

Windows PowerShell 5.1 或 PowerShell 7 在共用安裝根目錄執行。以實際檔案路徑取代下例。

```powershell
& ./tools/check-progress.ps1 -Path 'C:\Projects\Example\tracker.xlsx' | ConvertTo-Json -Depth 8
```

在專案 AGENTS.md 的自訂區每行登記一個專案相對路徑，例如 `<!-- playbook-progress: tracking/team.xlsx -->`。亦辨識連結文字含「主管進度表」、「專案進度」、「進度追蹤表」或「Project Tracker」的 Markdown xlsx 連結。僅登記專案內檔案。外部參考檔改用單獨明確指定的檢查，避免自動跨專案存取。

- 更新、預演、-Check 的掃描摘要提供 ProgressTemplate（本次工具版本的內建範本）、ProgressDifferences、ProgressUnverified。專案報告 ProgressWorkbooks 保留逐檔逐表結果，NotDeclared 不代表驗證合格。未登記檔案不做全面搜尋。
- Match 表示可辨識的追蹤表符合內建狀態標準。Different 表示範圍、驗證選項、條件公式、字色或儲存格有差異。Review 表示需人工核對，含無法開啟、結構異常、超出限制或同步目錄只查入口。同步主檔先確認已釘選且本機可讀，再以明確檔案路徑單獨檢查。舊範本可繼續保留，核准後才修復副本。
- 只讀 xlsx，不執行公式、巨集或外部連結。每張表列出 ExpectedRange、ValidationRanges、ColorRanges。ColorDifferences 提供預期 RGB 與讀到的 ARGB。InvalidStatusCount 統計不合規及需核實的公式儲存格，Issues 最多列出前十個狀態座標。

### 逐表判定及自訂範本

預設在第 1～20 列尋找唯一的 Status 或「狀態」，從下一列起核對至第 1048576 列。檢查包含隱藏工作表。只有圖表頁及符合內建標題與欄位特徵的「填寫規範」可直接列入 SkippedSheets。其他表即使已有一張符合，仍須逐一辨識。找不到或有多個候選、登記的工作表缺漏或內容無法確認時列 Review，保留其他表的檢查結果。

已獲核准的自訂範本可在專案 AGENTS.md 每表寫一行。以下僅為格式示例，Approval 填寫實際核准紀錄識別，不要填入機密。工具只核對宣告與實際格式，核准依據由專案維護者確認。沒有核准的差異不得自動轉為例外。

```text
<!-- playbook-sheet: {"File":"tracking/team.xlsx","Sheet":"Plan","Cell":"K5","Header":"Phase","Approval":"Decision-12","Colors":{"Open":"BF8F00","Done":"548235"}} -->
```

- File 亦登記工作簿，限專案內相對路徑。Sheet、Cell、Header 對應表名、表頭位置和表頭原文。Colors 可省略並沿用預設標準，指定時按下拉順序提供完整選項與六位 RGB 色碼。不得使用空白核准識別。同表重複宣告或欄位錯誤要先修正。直接執行 check-progress.ps1 時可將同一 JSON 經 ConvertFrom-Json 後作為 -SheetProfile 傳入，限一次一檔。
- 只有符合登記規則的工作表才標 ApprovedCustom。即使是核准範本，資料、範圍或字色偏離仍會列出差異。支援直接字串比較、反向比較、欄絕對列相對、cellIs 等於，以及可直接解析的 RGB 與未調色主題色。不能可靠判定的主題色、非零 tint 或特殊範圍保留待確認。工具不求值，不改寫自訂公式。
- ExpectedSheets 含待確認及缺少的登記表，CheckedSheets 為已檢查表，SkippedCount 為已辨識的非追蹤頁，PendingSheets 為待確認表。總表 ProgressSheets 分列 Expected、Checked、Skipped、Pending。整檔無法開啟時不推算工作表數，改計入 ProgressUnverified。混合差異與未驗證頁的工作簿可同時計入 ProgressDifferences 和 ProgressUnverified。
- 同步專案自動掃描僅查入口。本機專案內的同步檔也不自動讀取。明確指定單一檔案時需確認本機已釘選、無離線或召回標記，重新解析點需通過雲端標記查驗。無法辨認時停止讀取，不自動下載。不要為了檢查而變更同步設定。

### 容量與錯誤判讀

封裝與展開總量分別限 64 MiB，單一 XML 或關聯檔限 32 MiB，最多 1024 個封裝項目。對應 PackageLimit、ExpandedLimit、XmlLimit、EntryLimit。資料列及共用字串採串流讀取。單表最多 150 萬個儲存格、4096 組驗證及條件格式，工作簿最多 50 萬筆共用字串。逐列及工作表之間檢查 120 秒軟性時間預算，不保證中斷已阻塞的檔案 I/O。

Missing、Locked、AccessDenied 分別代表找不到、鎖定及權限不足。InvalidPackage、InvalidXml、InvalidCell 需先核對備份和結構。個別檔案或工作表失敗時繼續檢查其餘項目。禁止直接用復原結果覆蓋原始檔。檢查不能取代桌面 Excel 開啟或業務驗收。
