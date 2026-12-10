# spec-gate-hook.ps1 - the client side of the spec gate (AskedNotTrained).
#
# Registers on two events of an agent runtime:
#   UserPromptSubmit : saves what the owner types in this chat, as typed and with its time (<state_dir>/words-<session>.md), and
#                      binds it to the spec it goes to: the one it names, else the one in progress. It is the text the spec
#                      gate compares the card against. The hook saves it: no agent copies it.
#   PreToolUse       : while the spec in <specs_dir>/<NNN-name>/ has no ON-SPEC verdict from `generalstaff spec check`:
#                      - denies writing in it, except its card file (spec.md by default) and the files always_allowed_files names;
#                      - denies every console command that is not read-only (closed list: what is not in it does not pass);
#                      - if the gate cannot be reached, nothing is written (it fails closed).
#                      Only exit code 0 with verdict ON-SPEC lets a write through. The spec a write touches is found also
#                      through links, 8.3 short names, forward slashes and relative paths; with several specs in one path, the last one counts.
#                      The gate's own files (its state, its config, its script) are never written by the agent.
# It calls generalstaff AS IT IS (spec check). It adds nothing to it. Its failures go to <state_dir>/errors.log.
#
# Usage:  spec-gate-hook.ps1 -Event UserPromptSubmit | PreToolUse  [-Config <file>]
#         The event JSON arrives on standard input. The config holds every path and the gate command: see spec-gate-hook.config.example.json.
param(
    [Parameter(Mandatory = $true)][ValidateSet('UserPromptSubmit', 'PreToolUse')][string]$Event,
    [string]$Config = ''
)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

# ---- configuration: one JSON file. Relative paths in it are relative to the file ----
if ([string]::IsNullOrWhiteSpace($Config)) { $Config = Join-Path $PSScriptRoot 'spec-gate-hook.config.json' }
if (-not (Test-Path -LiteralPath $Config -PathType Leaf)) { throw "spec-gate-hook: config file not found: $Config" }
$cfgDir = Split-Path -Parent $Config
$c = [IO.File]::ReadAllText($Config, $utf8) | ConvertFrom-Json
function Get-Cfg($key, $default) { $v = $c.$key; if ($null -ne $v) { return $v } return $default }    # a key that is present counts, even when empty
function From-Config([string]$p) { if ([IO.Path]::IsPathRooted($p)) { return $p } return (Join-Path $cfgDir $p) }
$SpecsDir = From-Config ([string](Get-Cfg 'specs_dir' ''))
if ([string]::IsNullOrWhiteSpace($SpecsDir)) { throw "spec-gate-hook: specs_dir is missing in $Config" }
$SpecDirPattern = [string](Get-Cfg 'spec_dir_pattern' '^\d{3}-')
$SpecFile = [string](Get-Cfg 'spec_file' 'spec.md')
$QuickFile = [string](Get-Cfg 'quick_task_file' '')               # the card of a folder that has no spec file (a quick task); empty disables it
$AlwaysAllowed = @(@(Get-Cfg 'always_allowed_files' (@($SpecFile) + $(if ($QuickFile) { $QuickFile } else { @() }))) | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { [string]$_ })
$OwnerWordsFile = [string](Get-Cfg 'owner_words_file' '')          # a file with the owner's words, as a copy an agent declares: only for specs that predate the hook; empty disables it
$ClosedMarker = [string](Get-Cfg 'closed_marker' '')               # a file with this name in the spec folder closes the spec; empty disables it
$RelativeBase = [string](Get-Cfg 'relative_paths_base' '')              # what relative paths inside console commands hang from; empty: the current directory
if ([string]::IsNullOrWhiteSpace($RelativeBase)) { $RelativeBase = (Get-Location).Path }
$Gate = $c.gate
if ($null -eq $Gate -or [string]::IsNullOrWhiteSpace([string]$Gate.command)) { throw "spec-gate-hook: gate.command is missing in $Config" }
$GateCommand = [string]$Gate.command
$GateTimeoutSec = 60
if ($null -ne $Gate.timeout_sec) { $GateTimeoutSec = [int]$Gate.timeout_sec }
$StateDir = From-Config ([string](Get-Cfg 'state_dir' (Join-Path $PSScriptRoot 'spec-gate-state')))
$Protected = @($StateDir, $Config, $PSCommandPath) + @(@(Get-Cfg 'protected_paths' @()) | ForEach-Object { From-Config ([string]$_) })

# Console commands that ONLY READ. With a spec that has no verdict, any verb that is not here is denied.
# Not here on purpose:
#   export, set, unset - they change the environment, and git obeys it: GIT_EXTERNAL_DIFF makes `git diff` run a program,
#                        GIT_CONFIG_* with core.fsmonitor makes `git status` run one;
#   uniq, xxd          - with two operands the second one is a file they write.
$ReadVerbs = @(Get-Cfg 'read_only_verbs' @(
    'ls', 'll', 'dir', 'cat', 'type', 'more', 'head', 'tail', 'wc', 'pwd', 'cd', 'echo', 'printf', 'write', 'grep', 'egrep', 'fgrep', 'rg', 'ag', 'find',
    'tree', 'stat', 'file', 'du', 'df', 'which', 'where', 'whereis', 'whoami', 'hostname', 'uname', 'printenv', 'sort', 'cut', 'tr',
    'diff', 'cmp', 'md5sum', 'sha1sum', 'sha256sum', 'jq', 'true', 'false', 'test', '[', 'nl', 'od', 'hexdump', 'strings', 'basename',
    'dirname', 'realpath', 'readlink', 'seq', 'sleep', 'exit', 'return', 'pushd', 'popd', 'dirs', 'getfacl', 'date', 'cls',
    'get-childitem', 'gci', 'get-content', 'gc', 'get-item', 'gi', 'get-itemproperty', 'gp', 'get-location', 'gl', 'get-date', 'get-filehash',
    'get-acl', 'test-path', 'select-string', 'sls', 'select-object', 'select', 'sort-object', 'sort', 'measure-object', 'measure', 'group-object',
    'group', 'format-list', 'fl', 'format-table', 'ft', 'format-wide', 'fw', 'out-string', 'out-null', 'write-output', 'write-host', 'compare-object',
    'join-path', 'split-path', 'resolve-path', 'convertfrom-json', 'convertto-json', 'get-command', 'get-help', 'get-member', 'set-location', 'sl'
)) | ForEach-Object { [string]$_ }
# git subcommands that only read. `git add` and `git commit` do not write the working tree, but they are not here: commit runs
# the repository hooks. A flow that closes a spec with a commit turns them on with allow_git_add_commit.
$ReadGit = @(@((@(Get-Cfg 'read_only_git_subcommands' @(
        'status', 'log', 'diff', 'show', 'rev-parse', 'ls-files', 'ls-tree', 'grep', 'blame', 'describe', 'cat-file', 'reflog', 'shortlog', 'name-rev', 'merge-base'
    )) + @($(if ([bool](Get-Cfg 'allow_git_add_commit' $false)) { 'add', 'commit' } else { @() })))) | ForEach-Object { [string]$_ })
$specName = $null

function Write-Json($object) {
    $json = $object | ConvertTo-Json -Compress -Depth 6
    $b = $utf8.GetBytes($json)
    $o = [Console]::OpenStandardOutput()
    $o.Write($b, 0, $b.Length)
    $o.Flush()
}
function Sha256([string]$raw) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($utf8.GetBytes($raw))) -replace '-', '').ToLower() } finally { $sha.Dispose() }
}
function Safe-Id([string]$s) { return ($s -replace '[^A-Za-z0-9-]', '') }
function Deny([string]$reason) {
    Write-Json @{ hookSpecificOutput = @{ hookEventName = 'PreToolUse'; permissionDecision = 'deny'; permissionDecisionReason = $reason } }
    exit 0
}
# Follows the links (junctions and symbolic) of a path: gives the real path of what is going to be touched.
function Resolve-RealPath([string]$path) {
    try { $full = [IO.Path]::GetFullPath(($path -replace '^\\\\\?\\', '')) } catch { return $path }
    try {
        if ($full -match '~') {
            # 8.3 short names (003-MA~1): each piece is changed for its real name; from the first one that does not exist, the path is left as it is
            $pieces = $full.Split('\')
            $walk = $pieces[0]
            for ($i = 1; $i -lt $pieces.Length; $i++) {
                if (-not $pieces[$i]) { continue }
                $itN = $null
                try { $itN = Get-Item -LiteralPath (Join-Path $walk $pieces[$i]) -Force -ErrorAction Stop } catch { }
                if (-not $itN) { $walk = Join-Path $walk (($pieces[$i..($pieces.Length - 1)]) -join '\'); break }
                $walk = Join-Path $walk $itN.Name
            }
            $full = [IO.Path]::GetFullPath($walk)
        }
        $dir = $full
        $loops = 0
        while ($dir -and -not (Test-Path -LiteralPath $dir)) { $dir = Split-Path -Parent $dir; $loops++; if ($loops -gt 40) { return $full } }
        if (-not $dir) { return $full }
        for ($i = 0; $i -lt 8; $i++) {
            $it = Get-Item -LiteralPath $dir -Force -ErrorAction Stop
            if (-not ($it.Attributes -band [IO.FileAttributes]::ReparsePoint)) { break }
            $target = @($it.Target) | Select-Object -First 1
            if ([string]::IsNullOrWhiteSpace([string]$target)) { break }
            $target = [string]$target
            if (-not [IO.Path]::IsPathRooted($target)) { $target = Join-Path (Split-Path -Parent $dir) $target }
            $rest = ''
            if ($full.Length -gt $dir.Length) { $rest = $full.Substring($dir.Length).TrimStart('\') }
            $full = if ($rest) { Join-Path $target $rest } else { $target }
            $dir = $target
            $full = [IO.Path]::GetFullPath($full)
        }
    } catch { }
    return $full
}
if (Test-Path -LiteralPath $SpecsDir) { $SpecsDir = Resolve-RealPath $SpecsDir } else { $SpecsDir = Resolve-RealPath ([IO.Path]::GetFullPath($SpecsDir)) }
$Protected = @($Protected | ForEach-Object { Resolve-RealPath ([string]$_) } | Sort-Object -Unique)
# A path inside a spec folder, with either slash: ...<specs_dir>[\/]NNN-name
$specInPath = '(?i)' + (([regex]::Escape($SpecsDir)) -replace '\\\\', '[\\/]') + '[\\/](' + ($SpecDirPattern -replace '^\^', '') + '[^\\/]+)'

# ---- state per chat: the owner's words and which spec each message goes to ----
function Words-File([string]$s) { return (Join-Path $StateDir ('words-' + $s + '.md')) }
function Assignment-File([string]$s) { return (Join-Path $StateDir ('assignment-' + $s + '.json')) }
function Read-Assignment([string]$s) {
    $v = @{ current = ''; specs = @{}; free = @() }
    $f = Assignment-File $s
    if (Test-Path -LiteralPath $f) {
        try {
            $o = [IO.File]::ReadAllText($f, $utf8) | ConvertFrom-Json
            $v.current = [string]$o.current
            $v.free = @($o.free | Where-Object { $null -ne $_ } | ForEach-Object { [int]$_ })
            foreach ($p in $o.specs.PSObject.Properties) { $v.specs[$p.Name] = @($p.Value | Where-Object { $null -ne $_ } | ForEach-Object { [int]$_ }) }
        } catch { }
    }
    return $v
}
function Save-Assignment([string]$s, $a) {
    $o = [ordered]@{ current = [string]$a.current; free = @($a.free | Where-Object { $null -ne $_ }); specs = [ordered]@{} }
    foreach ($k in @($a.specs.Keys | Sort-Object)) { $o.specs[$k] = @($a.specs[$k] | Where-Object { $null -ne $_ }) }
    [IO.File]::WriteAllText((Assignment-File $s), ($o | ConvertTo-Json -Compress -Depth 5), $utf8)
}
# The saved words of a chat: index -> @{ h = time; t = text }
function Read-Words([string]$s) {
    $r = @{}
    $f = Words-File $s
    if (-not (Test-Path -LiteralPath $f)) { return $r }
    $chunks = [regex]::Split([IO.File]::ReadAllText($f, $utf8), '(?m)^### (\d+)\|(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d)\r?$')
    for ($i = 1; $i -lt $chunks.Length; $i += 3) { $r[[int]$chunks[$i]] = @{ h = $chunks[$i + 1]; t = $chunks[$i + 2].Trim() } }
    return $r
}
# Is it a file of the gate itself (its state, its config, its script, or a protected path)?
function Test-Protected([string]$path) {
    foreach ($p in $Protected) {
        if ($path -ieq $p -or $path.StartsWith($p + '\', [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    return $false
}
# The paths a console command carries, as absolute paths: links are followed to see which spec they touch.
function Get-CommandPaths([string]$command) {
    $r = @()
    foreach ($m in [regex]::Matches($command, '[A-Za-z]:\\[^\s"''|;&<>]+|[^\s"''|;&<>=]*[\\/][^\s"''|;&<>=]*')) {
        $t = $m.Value.Trim('"', "'", ')', ',')
        if ($t -notmatch '[\\/]' -or $t -match '://') { continue }
        if ([IO.Path]::IsPathRooted($t)) { $r += $t } else { $r += (Join-Path $RelativeBase $t) }
    }
    return $r
}
# Calls the spec gate (gate.command from the config) on the card and the anchor, each one in a temporary file.
# Gives back the exit code of the gate, its verdict and all it printed: 0 ON-SPEC, 3 OFF-SPEC, 4 UNCLEAR, anything else: it could not check.
function Invoke-Gate([string]$cardBody, [string]$anchor) {
    $res = @{ exitCode = -1; verdict = $null; reason = ''; error = '' }
    $stage = Join-Path ([IO.Path]::GetTempPath()) ('spec-gate-' + [guid]::NewGuid().ToString('N'))
    try {
        New-Item -ItemType Directory -Force -Path $stage | Out-Null
        $fCard = Join-Path $stage 'card.md'
        $fAnchor = Join-Path $stage 'anchor.md'
        [IO.File]::WriteAllText($fCard, $cardBody, $utf8)
        [IO.File]::WriteAllText($fAnchor, $anchor, $utf8)
        $line = $GateCommand.Replace('{anchor}', $fAnchor).Replace('{card}', $fCard)
        $psi = New-Object System.Diagnostics.ProcessStartInfo
        $psi.FileName = $env:ComSpec                 # the command line runs through the shell, as it would from a console
        $psi.Arguments = '/d /s /c "' + $line + '"'
        $psi.UseShellExecute = $false
        $psi.RedirectStandardOutput = $true
        $psi.RedirectStandardError = $true
        $psi.CreateNoWindow = $true
        $psi.StandardOutputEncoding = $utf8
        $psi.StandardErrorEncoding = $utf8
        $p = [System.Diagnostics.Process]::Start($psi)
        $stdoutTask = $p.StandardOutput.ReadToEndAsync()
        $stderrTask = $p.StandardError.ReadToEndAsync()
        if (-not $p.WaitForExit([int]$GateTimeoutSec * 1000)) {
            try { $p.Kill() } catch { }
            $res.error = "the gate did not answer within $GateTimeoutSec seconds"
            return $res
        }
        $stdout = $stdoutTask.Result
        $stderr = $stderrTask.Result
        $res.exitCode = $p.ExitCode
        $i = $stdout.IndexOf('{')
        $j = $stdout.LastIndexOf('}')
        if ($i -ge 0 -and $j -gt $i) {
            try { $res.verdict = $stdout.Substring($i, $j - $i + 1) | ConvertFrom-Json } catch { }
        }
        $res.output = (($stdout + ' ' + $stderr) -replace '\s+', ' ').Trim()
    }
    catch { $res.error = $_.Exception.Message }
    finally { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
    return $res
}
# Does a console command only read? Closed list: a redirection to a file, a here-document, a block between braces or a verb
# that is not for reading deny it.
function Close-Token($st) {
    if ($st.skip) { $st.skip = $false; $st.token = ''; return }             # the value of a git option (-C <path>): it is not its subcommand
    if ($st.token) {
        if ($st.new) {
            if ($st.token -in @('do', 'then', 'else', 'elif', '!')) { $st.new = $true }
            else { $st.verbs.Add($st.token); $st.new = $false; if ($st.token -ieq 'git') { $st.afterGit = $true } }
        }
        elseif ($st.afterGit) {
            if ($st.token.StartsWith('-')) {
                # git options are skipped, but -c and --config-env are not read-only: they set configuration, and configuration
                # can make git run a program (core.fsmonitor on `git status`, core.pager, diff.external ...)
                if ($st.token -cmatch '^-[A-Za-z]*c(=.*)?$' -or $st.token -like '--config-env*') {      # -cmatch: -C <path> only changes the folder
                    $st.dangers.Add('it uses "git ' + $st.token + '", a configuration override, and configuration can make git run a program')
                }
                elseif ($st.token -cmatch '^-[A-Za-z]*C$') { $st.skip = $true }
            }
            else { $st.gitSubs.Add($st.token); $st.afterGit = $false }
        }
    }
    $st.token = ''
}
function Test-ReadOnly([string]$command) {
    $st = @{ token = ''; new = $true; afterGit = $false; skip = $false; verbs = (New-Object System.Collections.Generic.List[string]); gitSubs = (New-Object System.Collections.Generic.List[string]); dangers = (New-Object System.Collections.Generic.List[string]) }
    $redirect = $false; $heredoc = $false; $block = $false; $backtick = $false
    $i = 0; $n = $command.Length; $quote = [char]0
    while ($i -lt $n) {
        $c = $command[$i]
        if ($quote -ne [char]0) { if ($c -eq $quote) { $quote = [char]0 }; $i++; continue }
        if ($c -eq "'" -or $c -eq '"') { $quote = $c; $i++; continue }
        if ($c -eq '\' -and $i + 1 -lt $n) { $i += 2; continue }
        if ($c -eq [char]96) { $backtick = $true; $i++; continue }                          # a backtick: a hidden command (bash) or an escape (PowerShell)
        if ($c -eq '<' -and $i + 1 -lt $n -and $command[$i + 1] -eq '<') { $heredoc = $true; $i += 2; continue }
        if ($c -eq '>' -or ($c -eq '&' -and $i + 1 -lt $n -and $command[$i + 1] -eq '>')) {
            $j = $i
            if ($command[$j] -eq '&') { $j++ }
            $j++
            if ($j -lt $n -and $command[$j] -eq '&') { $i = $j + 1; continue }            # >&1 : duplicates a descriptor, it does not write a file
            while ($j -lt $n -and [char]::IsWhiteSpace($command[$j])) { $j++ }
            $redirectTarget = ''
            while ($j -lt $n -and -not [char]::IsWhiteSpace($command[$j]) -and $command[$j] -ne ';' -and $command[$j] -ne '|') { $redirectTarget += $command[$j]; $j++ }
            $dr = $redirectTarget.Trim('"', "'").ToLower()
            if ($dr -ne '/dev/null' -and $dr -ne 'nul' -and $dr -ne '$null') { $redirect = $true }
            $i = $j; continue
        }
        if ($c -eq ';' -or $c -eq '|' -or $c -eq '&' -or $c -eq "`n" -or $c -eq "`r" -or $c -eq '(' -or $c -eq ')') { Close-Token $st; $st.new = $true; $i++; continue }
        if ($c -eq '{' -or $c -eq '}') { Close-Token $st; $block = $true; $i++; continue }
        if ([char]::IsWhiteSpace($c)) { Close-Token $st; $i++; continue }
        $st.token += $c; $i++
    }
    Close-Token $st
    if ($heredoc) { return @{ ok = $false; why = 'it uses a block of text between lines (a here-document)' } }
    if ($block) { return @{ ok = $false; why = 'it carries a block of script between braces' } }
    if ($redirect) { return @{ ok = $false; why = 'it writes to a file with >' } }
    if ($backtick) { return @{ ok = $false; why = 'it carries a command between backticks' } }
    if ($st.dangers.Count -gt 0) { return @{ ok = $false; why = $st.dangers[0] } }
    $lower = $command.ToLower()
    if ($lower -match '--output(=|\s)') { return @{ ok = $false; why = 'it writes to a file with --output' } }
    # searches that run a program: git grep -O (opens the files in a pager) and rg/ag --pre
    if ($lower -match 'git\s+grep[^|;&]*\s--?(o|open-files-in-pager)\b') { return @{ ok = $false; why = 'it uses git grep with a pager (it runs a program)' } }
    if ($lower -match '(^|[|;&\s(])(rg|ag|ripgrep)\s[^|;&]*--pre(=|\s)') { return @{ ok = $false; why = 'it uses --pre (it runs a program)' } }
    foreach ($v in $st.verbs) {
        $l = $v.ToLower()
        if ($l -eq 'git') { continue }
        if ($l -eq 'find' -and $lower -match ' -(delete|exec|ok|execdir|okdir|fprint|fprintf|fprint0|fls)\b') { return @{ ok = $false; why = 'it uses a find that deletes or runs' } }
        if ($l -eq 'sort' -and $lower -match ' -(o|output)\b') { return @{ ok = $false; why = 'it uses sort -o' } }
        if ($l -eq 'sed' -and $lower -match ' -(i[^ ]*|in-place)\b') { return @{ ok = $false; why = 'it uses sed -i' } }
        if ($l -eq 'date' -and $lower -match ' -(s|set)\b|--set(=|\s)') { return @{ ok = $false; why = 'it sets the clock with date' } }
        if ($ReadVerbs -notcontains $l) { return @{ ok = $false; why = ('it uses "' + $v + '", which is not for reading only') } }
    }
    foreach ($s in $st.gitSubs) {
        if ($ReadGit -notcontains $s.ToLower()) { return @{ ok = $false; why = ('it uses "git ' + $s + '", which is not for reading only') } }
    }
    return @{ ok = $true; why = '' }
}

try {
    if (-not (Test-Path -LiteralPath $StateDir)) { New-Item -ItemType Directory -Force -Path $StateDir | Out-Null }
    $verdictsDir = Join-Path $StateDir 'verdicts'
    if (-not (Test-Path -LiteralPath $verdictsDir)) { New-Item -ItemType Directory -Force -Path $verdictsDir | Out-Null }
    $reader = New-Object System.IO.StreamReader([Console]::OpenStandardInput(), $utf8)
    $raw = $reader.ReadToEnd()
    if ([string]::IsNullOrWhiteSpace($raw)) { exit 0 }
    $e = $raw | ConvertFrom-Json
    $session = Safe-Id ([string]$e.session_id)
    if ($session.Length -eq 0) { $session = 'no-session' }

    if ($Event -eq 'UserPromptSubmit') {
        $prompt = [string]$e.prompt
        if ([string]::IsNullOrWhiteSpace($prompt)) { exit 0 }
        $prompts = Read-Words $session
        $n = 1
        foreach ($k in @($prompts.Keys)) { if ([int]$k -ge $n) { $n = [int]$k + 1 } }
        [IO.File]::AppendAllText((Words-File $session), ("### " + $n + "|" + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + "`n" + $prompt + "`n"), $utf8)
        $a = Read-Assignment $session
        # which spec the message goes to: the one it names (if its folder exists); else the one in progress and not closed; else it stays free
        $named = $null
        if (Test-Path -LiteralPath $SpecsDir) {
            $dirs = @(Get-ChildItem -LiteralPath $SpecsDir -Directory | Where-Object { $_.Name -match $SpecDirPattern })
            foreach ($d in $dirs) {
                if ($prompt -match ('(?i)(?<![A-Za-z0-9-])' + [regex]::Escape($d.Name) + '(?![A-Za-z0-9-])')) { $named = $d.Name; break }
            }
            if (-not $named) {
                foreach ($m in [regex]::Matches($prompt, '(?i)\b(?:specs?|specifications?)[\\/\s]*(?:n[o.]?\.?\s*)?(\d+)(?!\d)')) {
                    $c2 = @($dirs | Where-Object { $_.Name.StartsWith($m.Groups[1].Value + '-') })
                    if ($c2.Count -eq 1) { $named = $c2[0].Name; break }
                }
            }
        }
        $target = $named
        if (-not $target -and $a.current -and (Test-Path -LiteralPath (Join-Path $SpecsDir $a.current))) {
            $closed = $false
            if ($ClosedMarker) { $closed = @(Get-ChildItem -LiteralPath (Join-Path $SpecsDir $a.current) -Filter $ClosedMarker -File -ErrorAction SilentlyContinue).Count -gt 0 }
            if (-not $closed) { $target = $a.current }
        }
        if ($named) { $a.current = $named }
        if ($target) {
            if (-not $a.specs.ContainsKey($target)) { $a.specs[$target] = @() }
            $a.specs[$target] = @($a.specs[$target]) + @($n)
        }
        else { $a.free = @($a.free) + @($n) }
        Save-Assignment $session $a
        exit 0
    }

    # ---------------- PreToolUse ----------------
    $tool = [string]$e.tool_name
    $path = $null
    $command = ''
    if ($tool -eq 'Write' -or $tool -eq 'Edit' -or $tool -eq 'MultiEdit') { $path = [string]$e.tool_input.file_path }
    elseif ($tool -eq 'NotebookEdit') { $path = [string]$e.tool_input.notebook_path }
    elseif ($tool -eq 'Bash' -or $tool -eq 'PowerShell') { $command = [string]$e.tool_input.command }
    else { exit 0 }

    # 0) the gate's own files are never written by the agent, with or without a spec in progress
    $protectedNote = 'SPEC GATE: that is a file of the spec gate itself (its state, its config or its script). The agent does not write there: a gate whose verdicts or script the gated agent can edit is no gate.'
    if ($path) {
        if (Test-Protected (Resolve-RealPath $path)) { Deny $protectedNote }
    }
    elseif ($command) {
        foreach ($t in (Get-CommandPaths $command)) {
            if (Test-Protected (Resolve-RealPath $t)) {
                $slP = Test-ReadOnly $command
                if (-not $slP.ok) { Deny $protectedNote }
                break
            }
        }
    }

    # 1) which spec this write touches: on the real path (links followed) the LAST specs folder counts; else the one the command names or the one in progress
    $inside = $false
    $leaf = $null
    if ($path) {
        $realPath = Resolve-RealPath $path
        $leaf = [IO.Path]::GetFileName($realPath)
        $ms = [regex]::Matches($realPath, $specInPath)
        if ($ms.Count -gt 0) { $specName = $ms[$ms.Count - 1].Groups[1].Value; $inside = $true }
    }
    $a = Read-Assignment $session
    if (-not $specName -and $command -and (Test-Path -LiteralPath $SpecsDir)) {
        foreach ($t in (Get-CommandPaths $command)) {
            $mm = [regex]::Matches((Resolve-RealPath $t), $specInPath)
            if ($mm.Count -gt 0) { $specName = $mm[$mm.Count - 1].Groups[1].Value; break }
        }
        if (-not $specName) {
            foreach ($d in @(Get-ChildItem -LiteralPath $SpecsDir -Directory | Where-Object { $_.Name -match $SpecDirPattern })) {
                if ($command -match ('(?i)(?<![A-Za-z0-9-])' + [regex]::Escape($d.Name) + '(?![A-Za-z0-9-])')) { $specName = $d.Name; break }
            }
        }
    }
    if (-not $specName -and $a.current) { $specName = $a.current }
    if (-not $specName) { exit 0 }
    $specDir = Join-Path $SpecsDir $specName
    if (-not (Test-Path -LiteralPath $specDir)) { exit 0 }       # its folder does not exist yet: it is allowed to be born
    # the real name of the folder (upper and lower case, in case it was written otherwise)
    try { $itSpec = Get-Item -LiteralPath $specDir -Force -ErrorAction Stop; if ($itSpec -and $itSpec.Name) { $specName = $itSpec.Name } } catch { }
    $saveIt = $false
    if ($a.current -ne $specName) { $a.current = $specName; $saveIt = $true }
    if (-not $a.specs.ContainsKey($specName) -and @($a.free).Count -gt 0) { $a.specs[$specName] = @($a.free); $a.free = @(); $saveIt = $true }
    if ($saveIt) { Save-Assignment $session $a }

    # 2) the card file: spec.md; without it, if there is tasks.md, it is a quick task and tasks.md rules
    $fCard = Join-Path $specDir $SpecFile
    $cardName = $SpecFile
    if ($QuickFile -and -not (Test-Path -LiteralPath $fCard)) {
        $fCard = Join-Path $specDir $QuickFile
        $cardName = $QuickFile
    }
    if (-not (Test-Path -LiteralPath $fCard)) {
        if ($inside -and ($AlwaysAllowed -contains $leaf)) { exit 0 }
        $noCard = "SPEC GATE: spec $specName has no $SpecFile yet$(if ($QuickFile) { " (nor $QuickFile, for a quick task)" }). Write $fCard first with what the owner asked for; until then nothing else is written in it."
        if ($command) {
            # nor through the console: only the commands that only read pass
            $sl = Test-ReadOnly $command
            if ($sl.ok) { exit 0 }
            Deny ("$noCard That console command does not pass because " + $sl.why + ".")
        }
        Deny $noCard
    }
    if ($inside -and ($AlwaysAllowed -contains $leaf)) { exit 0 }
    # console commands that only read always pass, without calling the gate; the others go to its verdict
    if ($command) {
        $sl = Test-ReadOnly $command
        if ($sl.ok) { exit 0 }
    }

    # 3) the owner's words for THIS spec: those of every chat of this project that spoke about it (the hook saves per chat which
    #    spec each message goes to), by time. Only those of that spec. So every chat of one spec compares it with the same words, and it is judged once.
    $sessions = @($session)
    foreach ($f in @(Get-ChildItem -LiteralPath $StateDir -Filter 'assignment-*.json' -File -ErrorAction SilentlyContinue)) {
        $s = $f.Name.Substring('assignment-'.Length)
        $s = $s.Substring(0, $s.Length - 5)
        if ($s.Length -gt 0 -and $sessions -notcontains $s) { $sessions += $s }
    }
    $entries = @()
    foreach ($s in $sessions) {
        $aS = Read-Assignment $s
        if ($aS.specs.ContainsKey($specName) -and @($aS.specs[$specName]).Count -gt 0) {
            $pr = Read-Words $s
            foreach ($idx in @($aS.specs[$specName])) { $ii = [int]$idx; if ($pr.ContainsKey($ii)) { $entries += [pscustomobject]@{ h = [string]$pr[$ii].h; s = $s; t = [string]$pr[$ii].t } } }
        }
    }
    $entries = @($entries | Sort-Object h, s)
    $hasWords = ($entries.Count -gt 0)
    $fOwnerWords = Join-Path $specDir $OwnerWordsFile
    # the owner-words file only counts where the hook has no words of the owner (specs that predate it): the words of this chat are never copied by hand
    if ($OwnerWordsFile -and $inside -and $leaf -ieq $OwnerWordsFile) {
        if ($hasWords) { Deny "SPEC GATE: $OwnerWordsFile is not written by hand in spec $specName. This chat's owner words were saved by the hook when the owner wrote them; copying them by hand would only serve to fool the gate." }
        exit 0
    }
    if (-not $hasWords) {
        $copy = $null
        if ($OwnerWordsFile -and (Test-Path -LiteralPath $fOwnerWords)) { $copy = [IO.File]::ReadAllText($fOwnerWords, $utf8) }
        if (-not $copy) {
            Deny "SPEC GATE: the owner's words for spec $specName are missing. This chat has no message from the owner registered for that spec (the hook saves them from the moment it is installed, and binds them to the spec they name or to the one in progress). Ask the owner to tell you in this chat what they want for this spec, or create $fOwnerWords with their literal words and declare at its top that it is your copy."
        }
        $anchor = "Copy an agent declares in $OwnerWordsFile (the hook did not save it; it is the agent's version):`n`n" + $copy
    }
    else {
        $parts = @()
        foreach ($entry in $entries) { $parts += ("### " + $entry.h + "`n" + $entry.t) }
        $anchor = "The owner's words for spec $specName, exactly as typed, oldest first. Saved by the hook when the owner wrote them (no agent copied them):`n`n" + ($parts -join "`n`n")
    }
    $cardBody = [IO.File]::ReadAllText($fCard, $utf8)
    $cardHash = Sha256 $cardBody
    $anchorHash = Sha256 $anchor

    # 4) the verdict: the same card with the same words is not paid for twice (it holds for every chat of the spec)
    $fVerdict = Join-Path $verdictsDir ($specName + '.json')
    $ver = $null
    if (Test-Path -LiteralPath $fVerdict) {
        try {
            $v = [IO.File]::ReadAllText($fVerdict, $utf8) | ConvertFrom-Json
            if ($v.cardHash -eq $cardHash -and $v.anchorHash -eq $anchorHash) { $ver = $v }
        } catch { }
    }
    if (-not $ver) {
        $r = Invoke-Gate $cardBody $anchor
        $ver = [pscustomobject]@{
            cardHash = $cardHash; anchorHash = $anchorHash; exitCode = $r.exitCode
            verdict = $(if ($r.verdict) { [string]$r.verdict.verdict } else { '' })
            no_anchor = $(if ($r.verdict) { ([bool]$r.verdict.no_anchor) } else { $false })
            reason = $(if ($r.verdict) { [string]$r.verdict.reason } else { '' })
            output = [string]$r.output; error = [string]$r.error; time = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
        }
        # only the verdicts of the gate are saved (0, 3, 4); a connection failure is tried again on the next write
        if ($ver.exitCode -eq 0 -or $ver.exitCode -eq 3 -or $ver.exitCode -eq 4) {
            try { [IO.File]::WriteAllText($fVerdict, ($ver | ConvertTo-Json -Compress -Depth 4), $utf8) } catch { }
        }
    }
    $passed = ($ver.exitCode -eq 0) -and ([string]$ver.verdict -eq 'ON-SPEC') -and (-not [bool]$ver.no_anchor)
    if ($passed) { exit 0 }

    # 5) why it did not pass, told to the agent
    if ($ver.exitCode -eq 3) {
        $reason = "SPEC GATE: generalstaff spec check REJECTED spec $specName. It is not what the owner asked: it adds something not asked, or drops something asked. Reason, with the line that fails: $($ver.reason)"
    }
    elseif ($ver.exitCode -eq 4) {
        $reason = "SPEC GATE: generalstaff spec check could not decide whether spec $specName is what the owner asked. Reason: $($ver.reason) Clarify $cardName."
    }
    elseif ($ver.exitCode -eq 0) {
        $reason = "SPEC GATE: generalstaff spec check let spec $specName through, but says the owner's words are missing (no_anchor)."
    }
    else {
        $reason = "SPEC GATE: spec $specName could not be checked (exit code $($ver.exitCode)). What the gate returned: $($ver.output) $($ver.error) While it cannot be checked, nothing is written in this spec. If it happens again, tell the owner."
    }
    if ($command) {
        # console command with a spec that did not pass: only those that only read go through
        $sl = Test-ReadOnly $command
        if ($sl.ok) { exit 0 }
        Deny ("$reason That console command does not pass because " + $sl.why + ". While the spec does not pass, this chat only allows commands that only read (ls, cat, grep, find, git status/log/diff...): none that writes, deletes, copies, installs or runs programs.")
    }
    Deny $reason
}
catch {
    $msg = $_.Exception.Message
    try { [IO.File]::AppendAllText((Join-Path $StateDir 'errors.log'), ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' ' + $Event + ' ' + $msg + "`r`n"), $utf8) } catch { }
    # it fails closed only inside a spec; in the rest of the project it does not get in the way
    if ($specName) { Deny "SPEC GATE: the hook failed while looking at spec $specName ($msg). Nothing is written in it until it works. Tell the owner." }
    exit 0
}
exit 0
