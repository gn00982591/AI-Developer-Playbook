# Git Rules

適用於 Branch、Commit、Diff 與版本控制相關任務。

## 規則

- 修改前先確認目前 Branch 與工作目錄狀態。
- 不覆蓋使用者尚未提交的變更。
- Commit 應只包含本次 Change 相關內容。逐一指定本次檔案暫存；檔案混有其他變更時，只暫存相關區塊（例如 `git add -p -- <path>`）。提交前以 `git diff --cached` 核對暫存範圍。
- 建立提交或 PR 前，依下方規則核對訊息與實際變更。
- 全面審查以指定提交的完整檔案樹為準；變更複查以 Git Diff 與直接相依檔案為準。
- 需要建立 Branch 時，名稱應能反映需求或變更主題。
- 不執行 force push、history rewrite 或破壞性操作，除非使用者明確要求。

## 所有專案的 Git 訊息

所有採用本版的專案共用以下規則。新提交的標題與內文、PR 標題及 squash 最終提交訊息使用英文。討論、進度與 PR 說明沿用使用者或專案指定語言。保留原始識別字、錯誤原文與工具必要的 metadata。工具自動產生的 merge、revert 訊息可保留原格式。既有歷史不因本規則改寫。

### 標題與內文

- 採用 Conventional Commits，標題寫成 `type(scope): description`。type 與 scope 用小寫，冒號後空一格。英文摘要以原形動詞開頭，說明具體結果，句尾不加句點。整行以 72 字元內為目標。
- 每筆提交聚焦一個目的。能獨立審查與還原的無關變更分開提交。PR 標題概括整體目的。合併前檢查 squash 預填內容，避免把非英文 PR 說明直接帶入提交。
- 只有行為限定特定環境時才在標題標示 DEV 等環境名。需要補充時空一行，再用英文記錄原因、相容性、遷移與實際驗證結果。未執行的驗證不可寫成通過。不得放入密鑰、個資或敏感資料。

### 依變更目的選 type

| Type | 用途 |
| --- | --- |
| `feat` | 新增功能或能力 |
| `fix` | 修正偏離預期的行為 |
| `refactor` | 重整實作並維持外部行為 |
| `perf` | 改善效能 |
| `docs` | 文件、規格與規則 |
| `test` | 新增或調整測試 |
| `style` | 僅調整程式格式 |
| `build` | 建置、打包與相依套件 |
| `ci` | CI/CD 工作流程與部署自動化 |
| `chore` | 其他例行維護 |
| `revert` | 撤銷既有提交，內文指出原提交 |

### 依主要影響範圍選 scope

各專案可在專案 AGENTS.md 或既有規則維護 scope 清單。已有清單就沿用，否則優先使用歷史中一致的模組名稱，再依實際模組取簡短名稱。跨模組時選主要受影響功能。功能連帶修改資料表或翻譯時沿用功能 scope，獨立的結構或翻譯工作才用 `schema` 或 `i18n`。依實際差異判斷用途，不能只憑檔名分類。

```text
feat(vcard): add private card management
fix(dsp): restrict company options to authorized companies
fix(schema): preserve existing values during migration
test(schema): cover migration compatibility checks
docs(git): standardize English commit messages
```

## AI Developer Playbook 版次管理

將已確認的變更推送或合併至 `main` 即觸發正式發布。一次推送內含多筆提交時，整批發一版，Tag 指向該次推送最後一筆提交。PR 合併使用進入 `main` 的提交。從 v0.40 的下一版開始，GitHub Actions 自動遞增次版號，例如 v0.40 → v0.41 → v0.42。GitHub Release 標題使用專案名稱加上 Tag，例如 `AI-Developer-Playbook v0.42`。

[發布工作流程](../.github/workflows/release.yml) 會用 GitHub 產生的 PR 發布說明與直接提交的摘要公開發布，再將版號、台灣日期、說明及 Release 連結寫入 `CHANGELOG.md`。提交訊息及 PR 標題應能說明修改目的。驗證結果以實際執行紀錄為準。

每次執行會核對 `main` 的分支活動、推送工作紀錄與既有 Tag。含多個提交的推送只取最後一筆，PR 合併取實際進入 `main` 的提交。Actions 自己回寫 `CHANGELOG.md` 的提交略過。若某次推送跳過 CI，下一次推送或每小時的排程會核對並補發。要立即核對，可到 [Publish Playbook releases](https://github.com/gn00982591/AI-Developer-Playbook/actions/workflows/release.yml) 選擇 **Run workflow**，分支選 `main`。重跑會接續缺少的 Release、變更紀錄或版本包。

自 v0.41 起，每個 Release 的 **Assets** 提供 `AI-Developer-Playbook-vX.Y.zip`，其中 `vX.Y` 是實際 Tag。檔案來自該 Tag，包內 `CHANGELOG.md` 收錄至該版為止。GitHub 內建的 **Source code** 反映 Tag 當下的提交，當版發布說明在後續提交才寫回。

交付前從 [Releases](https://github.com/gn00982591/AI-Developer-Playbook/releases) 核對公開版號與 Tag 提交，再從 `main` 回讀對應的 `CHANGELOG.md` 章節。
