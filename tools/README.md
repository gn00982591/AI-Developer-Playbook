# Tools

此資料夾保存 Playbook 的輔助工具。

## apply-preset.ps1

用途：將指定 Preset 所需的 `agents/*.md` 規則複製到目標 Project 的 `.ai-rules/`。

### 使用範例

PowerShell 範例請先進入 `D:\WorkGit\YFYTMSWeb\.agents\AI-Developer-Playbook`。從 CMD 呼叫的完整指令見 [Installation Snapshot 說明](../docs/Installation.md#snapshot-相容模式)；腳本仍需要 PowerShell。

```powershell
# 修 Bug。
.\tools\apply-preset.ps1 -Preset "bug-fix" -ProjectPath "D:\WorkGit\YFYTMSWeb"

# 新功能。
.\tools\apply-preset.ps1 -Preset "new-feature" -ProjectPath "D:\WorkGit\YFYTMSWeb"

# SQL 變更。
.\tools\apply-preset.ps1 -Preset "sql-change" -ProjectPath "D:\WorkGit\YFYTMSWeb"

# System Design。
.\tools\apply-preset.ps1 -Preset "system-design" -ProjectPath "D:\WorkGit\YFYTMSWeb"

# 低 Token 複查。
.\tools\apply-preset.ps1 -Preset "review-lite" -ProjectPath "D:\WorkGit\YFYTMSWeb"
```

### 語法說明

`-Preset` 傳入 `presets/` 中不含副檔名的檔名，例如 `bug-fix` 或 `review-lite`。

這套工具不會建立 `/Bug-Fix` Slash Command；套用語法是 PowerShell 指令。

### 行為

- 讀取 `presets/<preset>.md`。
- 找出其中引用的 `agents/*.md`。
- 在同一專案的暫存目錄複製本次 Preset 規則與共用 `security/`，逐檔核對後才替換 `.ai-rules/`。
- 若缺檔或複製失敗，原快照仍可使用。程序在替換途中中止時，重跑原指令復原。
- 不修改 Project 的 `AGENTS.md`。

詳細說明請見 `docs/Preset_Sync.md`。

## monthly-release-check.ps1

共用安裝會在每月首次使用時檢查 GitHub 最新正式版。每個帳號在同一台電腦的各專案共用安裝目錄下的 `release-check-yyyy-MM.txt`。失敗也計入當月一次，可隨時手動「檢查 Playbook」。無新版時保持安靜，有新版僅提示「更新 Playbook」。明示唯讀、離線、手動維護與鎖版專案略過。

Shared installs check the latest GitHub release on first use each local calendar month. Projects share one per-user, per-machine `release-check-yyyy-MM.txt` in the installation directory. Failures count as an attempt. “Check Playbook” remains available anytime. Only newer releases prompt “Update Playbook”. No automatic installation. Skip explicit read-only, offline, manual maintenance and pinned projects.
