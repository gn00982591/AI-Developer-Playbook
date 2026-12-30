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

- 採用 Conventional Commits，有明確模組時使用 `type(scope): description`，全專案變更或無合理範圍時可用 `type: description`。type 與 scope 用小寫，冒號後空一格。英文摘要以原形動詞開頭，說明具體結果，句尾不加句點。整行以 72 字元內為目標。
- 每筆提交聚焦一個目的。能獨立審查與還原的無關變更分開提交。PR 標題概括整體目的。合併前檢查 squash 預填內容，避免把非英文 PR 說明直接帶入提交。
- 只有行為限定特定環境時才在標題標示 DEV 等環境名。需要補充時空一行，再用英文記錄原因、相容性、遷移與實際驗證結果。未執行的驗證不可寫成通過。不得放入密鑰、個資或敏感資料。
- 不向下相容的變更在冒號前加 `!`，例如 `feat(api)!: replace legacy authentication endpoints` 或 `feat!: remove legacy configuration support`。提交內文以空行分隔英文頁尾 `BREAKING CHANGE: ...`，說明影響與遷移方式。標記不會自行改變版號或授權發布。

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

所有專案共用 type 與英文訊息格式。scope 由各專案決定，無須先建立字典。提交前依實際差異確認目的，再依下列順序選擇。

1. 優先遵循專案 AGENTS.md 或既有規則中的 scope 字典與命名方式。
2. 未定義時，沿用同一模組在 Git 歷史中一致的小寫名稱，避免同義詞混用。
3. 沒有可用歷史時，依主要功能、套件或元件命名，例如 `cart`、`parser`、`model`、`guide`。跨模組變更優先選主要功能。功能附帶的翻譯或結構調整沿用功能範圍。
4. 仍無明確名稱時，參考下表。可按需新增簡短的小寫名稱，多字詞預設以連字號分隔。整體性變更或沒有合適名稱時省略 scope。

| 類別 | 可選 scope 與用途 |
| --- | --- |
| 應用 | `app` 應用程式、`ui` 介面、`api` 服務介面 |
| 安全 | `auth` 身分驗證、`permission` 權限管理 |
| 資料 | `database` 資料庫、`schema` 結構、`migration` 遷移 |
| 共用與整合 | `integration` 外部整合、`shared` 共用元件、`i18n` 國際化 |
| 系統 | `config` 設定、`logging` 日誌、`deps` 相依套件 |
| 工程 | `build` 建置、`deploy` 部署、`infra` 基礎設施、`workflow` 自動化流程 |
| 文件 | `docs` 說明文件、`spec` 規格 |

```text
feat(cart): support promotional discounts
fix(parser): preserve empty fields in CSV imports
perf(training): reduce memory usage during training
test(schema): cover migration compatibility checks
docs(guide): add installation instructions
build: upgrade runtime dependencies
docs: add initial project documentation
```

### 分支與專案管理

新分支預設使用 `<type>/<short-english-description>`，例如 `fix/parser-empty-fields`。專案另有命名規則時沿用專案規則。分支策略、版本編號及發布流程由各專案決定。Git hooks 與 CI 格式檢查按需啟用。這些規則不要求重命名既有分支，也不授權建立提交、推送、合併或發布。

## AI Developer Playbook 版次管理

將已確認的變更推送或合併至 `main` 即觸發正式發布。一次推送內含多筆提交時，整批發一版，Tag 指向該次推送最後一筆提交。PR 合併使用進入 `main` 的提交。從 v0.40 的下一版開始，GitHub Actions 自動遞增次版號，例如 v0.40 → v0.41 → v0.42。GitHub Release 標題使用專案名稱加上 Tag，例如 `AI-Developer-Playbook v0.42`。

[發布工作流程](../.github/workflows/release.yml) 會用 GitHub 產生的 PR 發布說明與直接提交的摘要公開發布，再將版號、台灣日期、說明及 Release 連結寫入 `CHANGELOG.md`。提交訊息及 PR 標題應能說明修改目的。驗證結果以實際執行紀錄為準。

每次執行會核對 `main` 的分支活動、推送工作紀錄與既有 Tag。含多個提交的推送只取最後一筆，PR 合併取實際進入 `main` 的提交。Actions 自己回寫 `CHANGELOG.md` 的提交略過。若某次推送跳過 CI，下一次推送或每小時的排程會核對並補發。要立即核對，可到 [Publish Playbook releases](https://github.com/gn00982591/AI-Developer-Playbook/actions/workflows/release.yml) 選擇 **Run workflow**，分支選 `main`。重跑會接續缺少的 Release、變更紀錄或版本包。

自 v0.41 起，每個 Release 的 **Assets** 提供 `AI-Developer-Playbook-vX.Y.zip`，其中 `vX.Y` 是實際 Tag。檔案來自該 Tag，包內 `CHANGELOG.md` 收錄至該版為止。GitHub 內建的 **Source code** 反映 Tag 當下的提交，當版發布說明在後續提交才寫回。

交付前從 [Releases](https://github.com/gn00982591/AI-Developer-Playbook/releases) 核對公開版號與 Tag 提交，再從 `main` 回讀對應的 `CHANGELOG.md` 章節。
