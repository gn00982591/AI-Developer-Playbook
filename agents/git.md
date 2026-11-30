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

將已確認的變更推送或合併至 `main` 即觸發正式發布。一次推送內含多筆提交時，整批發一版，Tag 指向該次推送最後一筆提交。PR 合併使用進入 `main` 的提交。從 v0.40 的下一版開始，GitHub Actions 自動遞增次版號，例如 v0.40 → v0.41 → v0.42。GitHub Release 標題使用專案名稱加上 Tag，例如 `AI-Developer-Playbook v0.42`。

[發布工作流程](../.github/workflows/release.yml) 會用 GitHub 產生的 PR 發布說明與直接提交的摘要公開發布，再將版號、台灣日期、說明及 Release 連結寫入 `CHANGELOG.md`。提交訊息及 PR 標題應能說明修改目的。驗證結果以實際執行紀錄為準。

發布工作依序處理 `main` 的推送，重跑時沿用同一提交已建立的 Tag 與 Release。回寫變更紀錄使用此工作流程的 `GITHUB_TOKEN`，同一版只記錄一次。若中斷，可到 [Publish Playbook releases](https://github.com/gn00982591/AI-Developer-Playbook/actions/workflows/release.yml) 選擇 **Run workflow**、分支 `main`，接續尚未完成的發布或回寫。

交付前從 [Releases](https://github.com/gn00982591/AI-Developer-Playbook/releases) 核對公開版號與 Tag 提交，再從 `main` 回讀對應的 `CHANGELOG.md` 章節。
