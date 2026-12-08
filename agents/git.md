# Git Rules

適用於 Branch、Commit、Diff 與版本控制相關任務。

## 規則

- 修改前先確認目前 Branch 與工作目錄狀態。
- 不覆蓋使用者尚未提交的變更。
- Commit 應只包含本次 Change 相關內容。逐一指定本次檔案暫存；檔案混有其他變更時，只暫存相關區塊（例如 `git add -p -- <path>`）。提交前以 `git diff --cached` 核對暫存範圍。
- Commit message 要能說明變更目的，不使用無意義訊息。
- 全面審查以指定提交的完整檔案樹為準；變更複查以 Git Diff 與直接相依檔案為準。
- 需要建立 Branch 時，名稱應能反映需求或變更主題。
- 不執行 force push、history rewrite 或破壞性操作，除非使用者明確要求。

## AI Developer Playbook 版次管理

將已確認的變更推送或合併至 `main` 即觸發正式發布。一次推送內含多筆提交時，整批發一版，Tag 指向該次推送最後一筆提交。PR 合併使用進入 `main` 的提交。從 v0.40 的下一版開始，GitHub Actions 自動遞增次版號，例如 v0.40 → v0.41 → v0.42。GitHub Release 標題使用專案名稱加上 Tag，例如 `AI-Developer-Playbook v0.42`。

[發布工作流程](../.github/workflows/release.yml) 會用 GitHub 產生的 PR 發布說明與直接提交的摘要公開發布，再將版號、台灣日期、說明及 Release 連結寫入 `CHANGELOG.md`。提交訊息及 PR 標題應能說明修改目的。驗證結果以實際執行紀錄為準。

每次執行會核對 `main` 的分支活動、推送工作紀錄與既有 Tag。含多個提交的推送只取最後一筆，PR 合併取實際進入 `main` 的提交。Actions 自己回寫 `CHANGELOG.md` 的提交略過。若某次推送跳過 CI，下一次推送或每小時的排程會核對並補發。要立即核對，可到 [Publish Playbook releases](https://github.com/gn00982591/AI-Developer-Playbook/actions/workflows/release.yml) 選擇 **Run workflow**，分支選 `main`。重跑會接續缺少的 Release、變更紀錄或版本包。

自 v0.41 起，每個 Release 的 **Assets** 提供 `AI-Developer-Playbook-vX.Y.zip`，其中 `vX.Y` 是實際 Tag。檔案來自該 Tag，包內 `CHANGELOG.md` 收錄至該版為止。GitHub 內建的 **Source code** 反映 Tag 當下的提交，當版發布說明在後續提交才寫回。

交付前從 [Releases](https://github.com/gn00982591/AI-Developer-Playbook/releases) 核對公開版號與 Tag 提交，再從 `main` 回讀對應的 `CHANGELOG.md` 章節。
