param([Parameter(Mandatory)][string]$CodexHome)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
[void][IO.Directory]::CreateDirectory($CodexHome)
$file = Join-Path $CodexHome 'AGENTS.md'
$start = '<!-- playbook-shared:start -->'
$end = '<!-- playbook-shared:end -->'
$block = @"
$start
## 共用 Playbook 維護入口
收到「更新 Playbook」或「檢查 Playbook」時，先讀取「$repo\agents\update-playbook.md」，以該中央規則執行。共用安裝位於「$repo」。保留專案指定版本和 Snapshot。檢查時唯讀。
$end
"@
$s = ''
$enc = New-Object Text.UTF8Encoding($false,$true)
if (Test-Path -LiteralPath $file) {
    $reader = [IO.StreamReader]::new($file,$enc,$true)
    try { $s = $reader.ReadToEnd(); $enc = $reader.CurrentEncoding } finally { $reader.Dispose() }
}
if ($s.Contains($start) -or $s.Contains($end)) {
    $i = $s.IndexOf($start)
    $j = $s.IndexOf($end)
    if ($i -lt 0 -or $j -lt $i -or $s.LastIndexOf($start) -ne $i -or $s.LastIndexOf($end) -ne $j) {
        throw "Ambiguous markers in $file"
    }
    $new = $s.Substring(0,$i) + $block + $s.Substring($j+$end.Length)
} else {
    if ($s.Contains('更新 Playbook')) { Write-Warning 'Existing custom update rules retained. Check for conflicting instructions.' }
    $new = $s + "`r`n`r`n$block`r`n"
}
if ($new -cne $s) {
    if ($s.Length) { [IO.File]::Copy($file,"$file.$([guid]::NewGuid()).bak") }
    [IO.File]::WriteAllText($file,$new,$enc)
}
if ([IO.File]::ReadAllText($file) -cne $new) { throw 'Registration failed' }
Write-Output "Verified $file"
