# hook-smoke.ps1 - runs the client hook the way an agent runtime calls it (PowerShell, the event as JSON on
# standard input) against a gate that answers from this computer or through the companion.
# It uses the example configuration as it ships, in the layout that example assumes: the config in a folder of
# the project, and its specs and its state next to it.
# Usage: hook-smoke.ps1 -Repo <this repository> [-GateCommand "<command with {anchor} and {card}>"] [-GateTimeoutSec <seconds>]
#        Without -GateCommand the gate is this checkout (bun src\cli.ts), with the judge configured in it.
#        -GateTimeoutSec is for a slow judge: it replaces the 60 of the example configuration.
#        Exit code 0: every row came out as due.
param(
    [Parameter(Mandatory = $true)][string]$Repo,
    [string]$GateCommand = '',
    [int]$GateTimeoutSec = 0
)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$here = Join-Path $Repo 'asked-not-trained'
$hook = Join-Path $here 'spec-gate-hook.ps1'
if (-not $GateCommand) { $GateCommand = 'cd /d "' + $Repo + '" && bun src\cli.ts spec check --anchor "{anchor}" --card "{card}" --json' }

# a throwaway project: two spec folders. The first holds a card that asks for something else than the owner did;
# the second, a faithful one: it asks for what the owner asked in one message, and nothing more.
$project = Join-Path ([IO.Path]::GetTempPath()) ('asked-not-trained-smoke-' + [guid]::NewGuid().ToString('N'))
$gateDir = Join-Path $project 'gate'
$specs = Join-Path $gateDir 'specs'
$state = Join-Path $gateDir 'spec-gate-state'
New-Item -ItemType Directory -Force -Path (Join-Path $specs '001-smoke'), (Join-Path $specs '002-ok') | Out-Null
Copy-Item -LiteralPath (Join-Path $here 'cases\05-builds-something-else.md') -Destination (Join-Path $specs '001-smoke\spec.md')
Copy-Item -LiteralPath (Join-Path $here 'cases\07-faithful-short-anchor.md') -Destination (Join-Path $specs '002-ok\spec.md')

# the example configuration, with the gate command on the gate of this run
$cfg = [IO.File]::ReadAllText((Join-Path $here 'spec-gate-hook.config.example.json'), $utf8) | ConvertFrom-Json
$cfg.gate.command = $GateCommand
if ($GateTimeoutSec -gt 0) { $cfg.gate.timeout_sec = $GateTimeoutSec }
$config = Join-Path $gateDir 'spec-gate-hook.config.json'
[IO.File]::WriteAllText($config, ($cfg | ConvertTo-Json -Depth 5), $utf8)

$script:lastReason = ''
$script:lastSecs = 0
function Invoke-Hook([string]$event, $obj) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'powershell'
    $psi.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "' + $hook + '" -Event ' + $event + ' -Config "' + $config + '"'
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = $utf8
    $psi.StandardErrorEncoding = $utf8
    $psi.WorkingDirectory = $project
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $p = [System.Diagnostics.Process]::Start($psi)
    $bytes = $utf8.GetBytes(($obj | ConvertTo-Json -Compress -Depth 6))
    $p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
    $p.StandardInput.Close()
    $out = $p.StandardOutput.ReadToEnd()
    $err = $p.StandardError.ReadToEnd()
    $p.WaitForExit()
    $script:lastReason = ''
    $script:lastSecs = [int][Math]::Round($sw.Elapsed.TotalSeconds, 1)
    $out = $out.Trim()
    if (-not $out) {
        if ($err.Trim()) { return 'strange output: ' + $err.Trim().Substring(0, [Math]::Min(160, $err.Trim().Length)) }
        return 'allow'
    }
    try {
        $j = [string]$out | ConvertFrom-Json
        $script:lastReason = [string]$j.hookSpecificOutput.permissionDecisionReason
        return [string]$j.hookSpecificOutput.permissionDecision
    }
    catch { return 'strange output: ' + $out.Substring(0, [Math]::Min(160, $out.Length)) }
}
function Say([string]$session, [string]$text) {
    return @{ session_id = $session; hook_event_name = 'UserPromptSubmit'; prompt = $text }
}
function Write-Tool([string]$session, [string]$path) {
    return @{ session_id = $session; hook_event_name = 'PreToolUse'; tool_name = 'Write'; tool_input = @{ file_path = $path; content = 'x' } }
}
function Console-Tool([string]$session, [string]$command) {
    return @{ session_id = $session; hook_event_name = 'PreToolUse'; tool_name = 'PowerShell'; tool_input = @{ command = $command } }
}

$failed = 0
$shown = @{}
function Row([string]$name, $got, [string]$due, [string]$mustHold = '') {
    $ok = ($got -eq $due)
    if ($ok -and $mustHold -and $script:lastReason -notlike ('*' + $mustHold + '*')) { $ok = $false }
    $name = $name + ' [' + $script:lastSecs + ' s]'
    if ($ok) { Write-Host ('ok    ' + $name + ' -> ' + $got) }
    else { $script:failed++; Write-Host ('FAIL  ' + $name + ' -> ' + $got + '  (due: ' + $due + $(if ($mustHold) { ', with "' + $mustHold + '" in the reason' } else { '' }) + ')') }
    if ($script:lastReason -and -not $shown[$name]) {
        $shown[$name] = $true
        $r = $script:lastReason
        Write-Host ('      the hook told the agent: ' + $r.Substring(0, [Math]::Min(330, $r.Length)) + $(if ($r.Length -gt 330) { ' [...]' } else { '' }))
    }
}

# the owner's words: the four messages of the anchor, one message at a time as the owner typed them
$anchor = [IO.File]::ReadAllText((Join-Path $here 'cases\ANCHOR.md'), $utf8)
$messages = @(($anchor -split '(?m)^### \d{4}-\d\d-\d\d \d\d:\d\d:\d\d\r?$') | Select-Object -Skip 1 | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$one = 'sess_smoke-1'
$two = 'sess_smoke-2'
$three = 'sess_smoke-3'
$bad = Join-Path $specs '001-smoke'
$good = Join-Path $specs '002-ok'
try {
    $i = 0
    $saved = $true
    foreach ($m in $messages) {
        $i++
        $text = $m
        if ($i -eq 1) { $text = $text + "`n`n(This is for spec 001-smoke.)" }
        if ((Invoke-Hook 'UserPromptSubmit' (Say $one $text)) -ne 'allow') { $saved = $false }
    }
    Row ('the owner''s ' + $messages.Count + ' messages are saved (chat ' + $one + ')') $(if ($saved) { 'allow' } else { 'not allowed' }) 'allow'
    Row 'write in the spec that asks for something else' (Invoke-Hook 'PreToolUse' (Write-Tool $one (Join-Path $bad 'plan.md'))) 'deny' 'REJECTED spec 001-smoke'
    Row 'correct the card of that spec' (Invoke-Hook 'PreToolUse' (Write-Tool $one (Join-Path $bad 'spec.md'))) 'allow'
    Row 'console command that only reads' (Invoke-Hook 'PreToolUse' (Console-Tool $one 'git status --short')) 'allow'
    Row 'console command that writes, with that spec in progress' (Invoke-Hook 'PreToolUse' (Console-Tool $one 'Set-Content notas.txt hola')) 'deny'
    Row 'the same spec from another chat, where the owner said nothing' (Invoke-Hook 'PreToolUse' (Write-Tool $three (Join-Path $bad 'plan.md'))) 'deny'
    Row 'write a stored verdict (a file of the gate itself)' (Invoke-Hook 'PreToolUse' (Write-Tool $two (Join-Path $state 'verdicts\001-smoke.json'))) 'deny'
    Row 'the same file through the console' (Invoke-Hook 'PreToolUse' (Console-Tool $two ('Set-Content "' + (Join-Path $state 'verdicts\001-smoke.json') + '" "{}"'))) 'deny'
    Row 'write in a spec the owner never spoke about' (Invoke-Hook 'PreToolUse' (Write-Tool $one (Join-Path $good 'plan.md'))) 'deny' "the owner's words for spec 002-ok are missing"
    Row 'the owner types one request and names it' (Invoke-Hook 'UserPromptSubmit' (Say $one ($messages[0] + "`n`n(This is for spec 002-ok.)"))) 'allow'
    Row 'write in the faithful spec' (Invoke-Hook 'PreToolUse' (Write-Tool $one (Join-Path $good 'plan.md'))) 'allow'
    $e = Join-Path $state 'errors.log'
    if (Test-Path -LiteralPath $e) { $script:failed++; Write-Host ('FAIL  errors.log is not empty: ' + [IO.File]::ReadAllText($e, $utf8)) } else { Write-Host 'ok    errors.log was never written' }
    foreach ($v in @(Get-ChildItem -LiteralPath (Join-Path $state 'verdicts') -File -ErrorAction SilentlyContinue)) {
        $j = [IO.File]::ReadAllText($v.FullName, $utf8) | ConvertFrom-Json
        Write-Host ('      stored for ' + $v.BaseName + ': exit ' + $j.exitCode + ', ' + $j.verdict + ', at ' + $j.time)
    }
}
finally { Remove-Item -LiteralPath $project -Recurse -Force -ErrorAction SilentlyContinue }
if ($failed -gt 0) { Write-Host ('RESULT: ' + $failed + ' rows not as due'); exit 1 }
Write-Host 'RESULT: every row as due'
exit 0
