# Using AI Developer Playbook

[繁體中文](Usage.md) · [Repository](../README.md)

Ask in English or Traditional Chinese. Say “Reply in English” or “請用繁體中文” to switch for this conversation. You can also specify a language for just one deliverable. For example, “Explain the fix in English and write the release notes in Traditional Chinese.”

An explicit choice takes precedence over the project language, followed by the main language of your request. For ambiguous mixed input, the agent keeps the conversation language or defaults to Traditional Chinese. Commands, file paths, identifiers, raw errors and required template fields retain their original form.

## Get started

For a first Windows installation, ask your agent to read [the installation guide](Installation.md) from the latest stable release of [AI Developer Playbook](https://github.com/gn00982591/AI-Developer-Playbook), confirm your project parent folders and explain the shared setup in English. Check that the release includes bilingual entries. After installation, open a new conversation and ask “Check Playbook”. Confirm the active version, source and scan roots.

For a standalone project, use the [project template](../templates/AGENTS.md). Existing custom entries may need manual review. Switching languages leaves pinned versions, snapshots and project overrides in place.

## Maintenance requests

| English | 繁體中文 | Effect |
| --- | --- | --- |
| Check Playbook | 檢查 Playbook | Read-only version and deployment check |
| Check weekly report format | 檢查週報格式 | Read-only comparison of active weekly report formats |
| Update Playbook | 更新 Playbook | Update the configured shared copy or eligible standalone copy |
| Repair Playbook | 修復 Playbook | Inspect first, then repair within the requested scope |
| Configure Playbook project roots | 設定 Playbook 專案目錄 | Specify the project parent folders to include |
| Switch to shared Playbook | 切換為共用 Playbook | Name the project to switch and preserve its overrides |

English requests are case-insensitive. Asking what a command does only requests an explanation. Both languages use the [same maintenance rules](../agents/update-playbook.md).

## Everyday work

- “Use Bug Fix to investigate the failing test. Explain the cause in English before editing.”
- “Use Review Lite to review the current changes. Report findings in Traditional Chinese.”
- “Summarize this week’s work in English using the existing weekly report template.”

To check language selection without changing files, ask “Check Playbook and explain the result in English”, then “請用繁體中文說明剛才的結果”. The second answer should reuse the findings without repeating the check.

## English Windows compatibility

The Chinese rules remain the source of truth. Use English names for new scripts and files. Keep existing Chinese paths intact. Save text as UTF-8 and include a BOM in PowerShell scripts containing non-ASCII text for Windows PowerShell 5.1.

The [Windows workflow](../.github/workflows/english-windows.yml) checks en-US settings, installs an older revision, upgrades it and verifies read-only checks on Windows PowerShell and PowerShell 7. Local Git tags and simulated release metadata isolate the test from public releases. This does not verify live GitHub connectivity or font rendering.
