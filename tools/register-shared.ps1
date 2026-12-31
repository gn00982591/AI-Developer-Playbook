param([Parameter(Mandatory)][string]$CodexHome,[switch]$Inspect,[string]$Repository,[System.Collections.IDictionary]$Report = @{})
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/playbook-io.ps1"
$operationLock = $null
if (!$Inspect) { $operationLock = Enter-BookLock }
try {
$repo = Split-Path $PSScriptRoot -Parent
if ($Repository) { $repo = $Repository }
$file = Join-Path $CodexHome 'AGENTS.md'
$start = '<!-- playbook-shared:start -->'
$end = '<!-- playbook-shared:end -->'
$v1 = @"
$start
## 共用 Playbook 維護入口
收到「更新 Playbook」或「檢查 Playbook」時，先讀取「$repo\agents\update-playbook.md」，以該中央規則執行。共用安裝位於「$repo」。保留專案指定版本和 Snapshot。檢查時唯讀。
$end
"@
$v2 = @"
$start
<!-- playbook-global:v2 -->
## 共用 Playbook
先遵循適用的專案 AGENTS.md，保留專案指定來源、版本、Preset、Snapshot 和覆寫。其餘專案含沒有 AGENTS.md 的新專案，預設讀取「$repo\templates\AGENTS.md」，依任務載入共用 Preset、Agent 及文件。範本中的 .agents/AI-Developer-Playbook/ 指「$repo」，資料與產出相對於實際專案。不需建立專案檔。
收到「更新 Playbook」、「檢查 Playbook」、「檢查週報格式」、「修復 Playbook」、「設定 Playbook 專案目錄」或「切換為共用 Playbook」時，先讀「$repo\agents\update-playbook.md」。檢查時唯讀。
$end
"@
$v3 = $v2.Replace('<!-- playbook-global:v2 -->','<!-- playbook-global:v3 -->').Replace($end,(@"
回覆、進度與產出支援繁體中文（zh-TW）和 English（en）。依使用者明示的語言及範圍，其次依專案指定語言，否則跟隨本次請求的主要語言。混用不明時沿用對話語言，仍不明用繁體中文。保留指定格式、指令、路徑、識別字和原始錯誤。切換語言不修改設定或授權。
Use Traditional Chinese or English as requested. “Reply in English” and「請用繁體中文」switch the conversation until changed unless limited to one response or deliverable. Translate explanations, keeping literal commands and evidence intact.
英文維護請求不分大小寫，等同以下中文指令。詢問用法或引用指令只說明，不執行。兩種 Check 均唯讀。
Check Playbook = 檢查 Playbook、Check weekly report format = 檢查週報格式、Update Playbook = 更新 Playbook、Repair Playbook = 修復 Playbook、Configure Playbook project roots = 設定 Playbook 專案目錄、Switch to shared Playbook = 切換為共用 Playbook。
$end
"@))
$v4 = $v3.Replace('playbook-global:v3','playbook-global:v4').Replace($end,(@"
每月首次使用共用 Playbook 時執行「$repo\tools\monthly-release-check.ps1」。明示唯讀、離線、手動維護及專案鎖版時略過。無輸出時不提示，有新版時提示版本及「更新 Playbook」，失敗時簡述原因並繼續原任務。不得自動安裝。
On first shared Playbook use each local calendar month, run "$repo\tools\monthly-release-check.ps1". Skip explicit read-only, offline, manual maintenance and pinned projects. Stay silent on empty output, report newer versions with "Update Playbook", and briefly report errors without blocking work. Never auto-install.
$end
"@))
$block = $v4.Replace('playbook-global:v4','playbook-global:v5').Replace($end,(@"
共用安裝執行 pb-update 時，即使同版也須同步、補裝並逐項驗證 Codex 與 Claude Code 官方技能。保留自訂內容，分列兩端差異，驗證不全不得宣告成功。
For shared pb-update runs, sync, repair and verify each official Codex and Claude Code skill even on the same release. Preserve custom content, report differences per client and never claim success without complete verification.
$end
"@))
if ((Get-BookPathKind $file) -eq 'Blocked') { throw 'Global entry unavailable' }
$existed = Test-Path -LiteralPath $file
$s = ''
$enc = New-Object Text.UTF8Encoding($false,$true)
if (Test-Path -LiteralPath $file) {
    $reader = [IO.StreamReader]::new($file,$enc,$true)
    try { $s = $reader.ReadToEnd(); $enc = $reader.CurrentEncoding } finally { $reader.Dispose() }
}
$original = $s
$legacy = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'legacy/global-v1.md')).Replace("`r",'').Trim().Replace('{repository}',$repo)
$match = [regex]::Match($s,([regex]::Escape($legacy).Replace('\n','\r?\n')))
if ($match.Success) { $s = $s.Remove($match.Index,$match.Length) }
if ($s.Contains($start) -or $s.Contains($end)) {
    $i = $s.IndexOf($start)
    $j = $s.IndexOf($end)
    if ($i -lt 0 -or $j -lt $i -or $s.LastIndexOf($start) -ne $i -or $s.LastIndexOf($end) -ne $j) {
        throw "Ambiguous markers in $file"
    }
    $managed = $s.Substring($i,$j+$end.Length-$i).Replace("`r",'')
    if (!$managed.Equals($v1.Replace("`r",'')) -and !$managed.Equals($v2.Replace("`r",'')) -and !$managed.Equals($v3.Replace("`r",'')) -and !$managed.Equals($v4.Replace("`r",'')) -and !$managed.Equals($block.Replace("`r",''))) { throw "Custom managed block in $file. Preserve and reconcile before retry." }
    $outside = $s.Remove($i,$j+$end.Length-$i)
    $new = $s.Substring(0,$i) + $block + $s.Substring($j+$end.Length)
} else {
    $outside = $s
    $new = $s + "`r`n`r`n$block`r`n"
}
if ($outside -match '更新 Playbook|更新共用 Playbook|本機專案預設使用共用 Playbook') { throw "Conflicting global Playbook instructions in $file. Review before registration." }
$scopeFile = Join-Path (Split-Path $repo -Parent) 'project-roots.json'
$scopeConflict = @()
if (Test-Path -LiteralPath $scopeFile) {
    $configured = @(foreach ($root in (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($scopeFile)))) {
        if (![IO.Path]::IsPathRooted($root)) { throw 'Invalid project-roots.json' }
        [IO.Path]::GetFullPath($root).TrimEnd('\')
    })
    $scopeConflict = @(foreach ($line in [regex]::Matches($new,'(?m)^本機指定的專案根目錄為[ \t]+([A-Za-z]:[\\/][^\r\n]+?)。[ \t]*\r?$')) {
        $path = [IO.Path]::GetFullPath($line.Groups[1].Value).TrimEnd('\')
        if ($path -notin $configured) { $path }
    })
    if ($scopeConflict.Count) {
        if ($Inspect) { return [pscustomobject]@{ Current=$false; Migrating=$match.Success; File=$file; ScopeConflict=$scopeConflict } }
        throw "Scope conflict. Preserve both files and reconcile: $($scopeConflict -join ', ')"
    }
    $new = [regex]::Replace($new,'(?m)^本機指定的專案根目錄為[ \t]+[A-Za-z]:[\\/][^\r\n]+?。[ \t]*\r?$','專案掃描範圍以共用安裝的 project-roots.json 為準。')
}
if ($Inspect) {
    return [pscustomobject]@{ Current=($new.Equals($original)); Migrating=$match.Success; File=$file; ScopeConflict=$scopeConflict }
}
[void][IO.Directory]::CreateDirectory($CodexHome)
if (!$new.Equals($original)) {
    if ($existed) { Save-BookText $file $new $enc -Backup -Expected $original }
    else { Save-BookText $file $new $enc -NewOnly }
}
if (!([IO.File]::ReadAllText($file)).Equals($new)) { throw 'Registration failed' }
$Report.SharedRules = 'Verified'
Write-Information "Shared rules verified: $file" -InformationAction Continue
$Report.Skills = 'Failed'
$Report.Clients = @{}
& "$PSScriptRoot/sync-skills.ps1" -CodexHome $CodexHome -Report $Report.Clients
if ($Report.Clients.Codex -notlike 'Verified (*)' -or $Report.Clients.Claude -notlike 'Verified (*)') {
    throw 'Incomplete client verification'
}
$Report.Skills = 'Verified'
Write-Output "Verified $file"

} finally { Exit-BookLock $operationLock }