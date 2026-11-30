# Git Rules

適用於 Branch、Commit、Diff 與版本控制相關任務。

## 規則

- 修改前先確認目前 Branch 與工作目錄狀態。
- 不覆蓋使用者尚未提交的變更。
- Commit 應只包含本次 Change 相關內容。
- Commit message 要能說明變更目的，不使用無意義訊息。
- Review 時以 Git Diff 為主要依據，不重新掃描整個 Repository。
- 需要建立 Branch 時，名稱應能反映需求或變更主題。
- 不執行 force push、history rewrite 或破壞性操作，除非使用者明確要求。

## AI Developer Playbook 版次管理

正式更新時，將版本號、日期與更新摘要寫入 `CHANGELOG.md`，與本次變更一同提交。同步至 GitHub 後，核對 `main` 上的提交與版次紀錄。

自 v0.40 起，在 `CHANGELOG.md` 新增正式版次標題，例如 `## v0.41 - 2026-12-01`。版號沿用 `v主版.次版`，需要時可加修訂號。該節填寫這版的變更與驗證，連同實作提交至 `main`。

[Publish Playbook releases](../.github/workflows/release.yml) 會在 `main` 的變更紀錄或發布流程更新時執行。它從 v0.40 起補齊尚缺的正式 Release，在該版首次進入 `main` 的提交建立同名 Tag，並以該次提交的版本章節作為公開說明。已公開的版本可直接沿用。現有同名 Tag 若指向不同提交，工作流程會回報衝突。

發布後從 [Releases](https://github.com/gn00982591/AI-Developer-Playbook/releases) 核對版號、Tag 的提交與發布說明。若上次中斷，可到 [Publish Playbook releases](https://github.com/gn00982591/AI-Developer-Playbook/actions/workflows/release.yml) 選擇 **Run workflow**，指定 `main` 以接續發布。
