# Repository 結構關係圖

依「Repository → 資料夾 → 檔案」呈現實際目錄層級。點選檔名可直接開啟對應內容。

- **AI-Developer-Playbook/**

    - **.github/** — 發布、測試與驗證

        - [scripts/publish_releases.py](../.github/scripts/publish_releases.py)
        - [tests/progress_fixtures.py](../.github/tests/progress_fixtures.py)
        - [tests/stress-progress.ps1](../.github/tests/stress-progress.ps1)
        - [tests/test-progress.ps1](../.github/tests/test-progress.ps1)
        - [tests/test-shared.ps1](../.github/tests/test-shared.ps1)
        - [tests/test-snapshot.ps1](../.github/tests/test-snapshot.ps1)
        - [tests/test_manual_recovery.py](../.github/tests/test_manual_recovery.py)
        - [tests/test_playbook.py](../.github/tests/test_playbook.py)
        - [workflows/release.yml](../.github/workflows/release.yml)
        - [workflows/english-windows.yml](../.github/workflows/english-windows.yml)
        - [workflows/verify-playbook.yml](../.github/workflows/verify-playbook.yml)

    - **agents/** — 共用規則

        - [code-comments.md](../agents/code-comments.md)

        - [core.md](../agents/core.md)
        - [meeting-minutes.md](../agents/meeting-minutes.md)
        - [update-playbook.md](../agents/update-playbook.md)
        - [weekly-report.md](../agents/weekly-report.md)
        - [project-progress.md](../agents/project-progress.md)
        - [data-access.md](../agents/data-access.md)
        - [explore.md](../agents/explore.md)
        - [propose.md](../agents/propose.md)
        - [apply.md](../agents/apply.md)
        - [dotnet.md](../agents/dotnet.md)
        - [frontend.md](../agents/frontend.md)
        - [archive.md](../agents/archive.md)
        - [sql.md](../agents/sql.md)
        - [git.md](../agents/git.md)
        - [testing.md](../agents/testing.md)
        - [system-design.md](../agents/system-design.md)
        - [diagramming.md](../agents/diagramming.md)
        - [code-review.md](../agents/code-review.md)
        - [token-saving.md](../agents/token-saving.md)

    - **presets/** — 主任務與建議流程

        - [requirement-intake.md](../presets/requirement-intake.md)
        - [bug-fix.md](../presets/bug-fix.md)
        - [new-feature.md](../presets/new-feature.md)
        - [sql-change.md](../presets/sql-change.md)
        - [system-design.md](../presets/system-design.md)
        - [review-lite.md](../presets/review-lite.md)

    - **docs/** — 安裝、使用與架構文件

        - [Backlog.md](../docs/Backlog.md)
        - `backlog/active/<ID>-<slug>/` — 有未完成待辦時建立；目前無待辦處理資料夾

        - [Installation.md](../docs/Installation.md)
        - [Usage.md](../docs/Usage.md)
        - [Usage.en.md](../docs/Usage.en.md)
        - [Workflow.md](../docs/Workflow.md)
        - [Code_Change_Workflow.md](../docs/Code_Change_Workflow.md)
        - [Temporary_Cleanup.md](../docs/Temporary_Cleanup.md)
        - [Repository_Structure.md](../docs/Repository_Structure.md)
        - [Data_Access.md](../docs/Data_Access.md)
        - [Architecture_Definitions.md](../docs/Architecture_Definitions.md)
        - [Stage_Execution.md](../docs/Stage_Execution.md)
        - [Spec_Strategy.md](../docs/Spec_Strategy.md)
        - [Main_Spec_Workflow.md](../docs/Main_Spec_Workflow.md)
        - [OPSX_Workflow.md](../docs/OPSX_Workflow.md)
        - [Token_Saving.md](../docs/Token_Saving.md)
        - [Preset_Application.md](../docs/Preset_Application.md)
        - [Preset_Sync.md](../docs/Preset_Sync.md)

        - **security/** — 開發資安索引與主題

            - [AI與雲端整合.md](../docs/security/AI與雲端整合.md)
            - [README.md](../docs/security/README.md)
            - [Local_Database_Testing.md](../docs/security/Local_Database_Testing.md)
            - [SQL_Manual_Execution.md](../docs/security/SQL_Manual_Execution.md)
            - [套件建置與部署.md](../docs/security/套件建置與部署.md)
            - [敏感資料與稽核復原.md](../docs/security/敏感資料與稽核復原.md)
            - [身分授權與資料存取.md](../docs/security/身分授權與資料存取.md)
            - [輸入輸出與外部連線.md](../docs/security/輸入輸出與外部連線.md)

    - **references/security/2026-11-16/** — 去識別化來源快照

        - [AI與雲端整合.md](../references/security/2026-11-16/AI與雲端整合.md)
        - [README.md](../references/security/2026-11-16/README.md)
        - [來源與版本核對.md](../references/security/2026-11-16/來源與版本核對.md)
        - [套件建置與部署.md](../references/security/2026-11-16/套件建置與部署.md)
        - [敏感資料與稽核復原.md](../references/security/2026-11-16/敏感資料與稽核復原.md)
        - [身分授權與資料存取.md](../references/security/2026-11-16/身分授權與資料存取.md)
        - [輸入輸出與外部連線.md](../references/security/2026-11-16/輸入輸出與外部連線.md)

    - **templates/** — 專案規則與交付範本

        - [AGENTS.md](../templates/AGENTS.md)
        - **main-specs/** — [主規格索引範本](../templates/main-specs/README.md)、[規格範本](../templates/main-specs/spec-template.md)
        - [project-progress.xlsx](../templates/project-progress.xlsx) — 紅色抬頭專案進度追蹤表

    - **tools/** — 安裝、同步與相容工具

        - [apply-preset.ps1](../tools/apply-preset.ps1)
        - [measure_context.py](../tools/measure_context.py)
        - [check_manual.py](../tools/check_manual.py)
        - [check-progress.ps1](../tools/check-progress.ps1)
        - [progress-audit.ps1](../tools/progress-audit.ps1)
        - [check-deployment.ps1](../tools/check-deployment.ps1)
        - [install-project.ps1](../tools/install-project.ps1)
        - [install-shared.ps1](../tools/install-shared.ps1)
        - [playbook-io.ps1](../tools/playbook-io.ps1)
        - [legacy/project-v0.78.md](../tools/legacy/project-v0.78.md)
        - [legacy/global-v1.md](../tools/legacy/global-v1.md)
        - [legacy/update-v1.md](../tools/legacy/update-v1.md)
        - [legacy/update-v2.md](../tools/legacy/update-v2.md)
        - [legacy/update-v0.81.md](../tools/legacy/update-v0.81.md)
        - [monthly-release-check.ps1](../tools/monthly-release-check.ps1)
        - [skill-commands.json](../tools/skill-commands.json) — 中英技能 / Bilingual skills
        - [sync-skills.ps1](../tools/sync-skills.ps1) — 同步技能 / Sync skills
        - [register-shared.ps1](../tools/register-shared.ps1)
        - [test-english-windows.ps1](../tools/test-english-windows.ps1)
        - [update-playbook.ps1](../tools/update-playbook.ps1)
        - [README.md](../tools/README.md)

    - [README.md](../README.md)
    - [AGENTS.md](../AGENTS.md)

    - [CHANGELOG.md](../CHANGELOG.md)

工作執行順序請見 [Playbook 工作流程](Workflow.md)。實際 Project 的資料夾責任請見 [Architecture Definitions](Architecture_Definitions.md) 與 [Spec Strategy](Spec_Strategy.md)。

- [tests/monthly-release-check.ps1](../tests/monthly-release-check.ps1)
