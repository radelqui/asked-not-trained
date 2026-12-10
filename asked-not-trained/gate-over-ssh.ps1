# gate-over-ssh.ps1 - runs the spec gate on another computer, over ssh (AskedNotTrained).
#
# The hook needs a gate command. When `generalstaff spec check` does not run on this computer, point the hook's
# gate.command at this script: it packs the anchor and the card, sends them in one ssh connection and prints what the
# gate answered there. It adds nothing to the remote generalstaff: it calls its usual `spec check` command.
#
# Usage:  gate-over-ssh.ps1 -Anchor <file> -Card <file> [-Config <file>]
#         The config holds the ssh entry and the remote command: see gate-over-ssh.config.example.json.
# Exits with the exit code of the gate: 0 ON-SPEC, 3 OFF-SPEC, 4 UNCLEAR, 1 could not check. When the gate cannot be
# reached, ssh's own code (255 on a connection failure) or -1: for the hook, anything that is not 0, 3 or 4 means
# "it could not check", and nothing is written.
param(
    [Parameter(Mandatory = $true)][string]$Anchor,
    [Parameter(Mandatory = $true)][string]$Card,
    [string]$Config = '',
    [int]$TimeoutSec = 60
)
$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Write-Text([string]$text) {
    $b = $utf8.GetBytes($text)
    $o = [Console]::OpenStandardOutput()
    $o.Write($b, 0, $b.Length)
    $o.Flush()
}

if ([string]::IsNullOrWhiteSpace($Config)) { $Config = Join-Path $PSScriptRoot 'gate-over-ssh.config.json' }
if (-not (Test-Path -LiteralPath $Config -PathType Leaf)) { [Console]::Error.WriteLine("gate-over-ssh: config file not found: $Config"); exit 2 }
$cfgDir = Split-Path -Parent $Config
$c = [IO.File]::ReadAllText($Config, $utf8) | ConvertFrom-Json
function From-Config([string]$p) { if ([IO.Path]::IsPathRooted($p)) { return $p } return (Join-Path $cfgDir $p) }
$sshConfig = [string]$c.ssh_config
$sshHost = [string]$c.ssh_host
$sshOptions = [string]$c.ssh_options
if ([string]::IsNullOrWhiteSpace($sshOptions)) { $sshOptions = '-o ConnectTimeout=12 -o ServerAliveInterval=5 -o ServerAliveCountMax=2 -o BatchMode=yes' }
$workDir = [string]$c.remote_workdir
$remoteCommand = [string]$c.remote_command
if ([string]::IsNullOrWhiteSpace($sshHost) -or [string]::IsNullOrWhiteSpace($workDir) -or [string]::IsNullOrWhiteSpace($remoteCommand)) {
    [Console]::Error.WriteLine('gate-over-ssh: the config needs ssh_host, remote_workdir and remote_command'); exit 2
}
if ($workDir -notmatch '^/' -or $workDir -match '[\s"''`$;{}]') {
    [Console]::Error.WriteLine('gate-over-ssh: remote_workdir must be an absolute path without spaces or quotes'); exit 2
}
if ($null -ne $c.timeout_sec) { $TimeoutSec = [int]$c.timeout_sec }

# One staging folder per call on the remote side: <remote_workdir>/spec-gate-<time><random>
$dir = $workDir.TrimEnd('/') + '/spec-gate-' + (Get-Date).ToString('yyyyMMddHHmmssfff') + ([guid]::NewGuid().ToString('N').Substring(0, 6))
$check = $remoteCommand.Replace('{dir}', '').Replace('{anchor}', '').Replace('{card}', '')
if ($remoteCommand -match '["`]' -or $check.Contains('{') -or $check.Contains('}')) {
    # a quote would break the grouping of the ssh argument; what is left of a placeholder would reach the gate as text
    [Console]::Error.WriteLine('gate-over-ssh: remote_command takes no double quote, no backtick and no placeholder other than {dir}, {anchor} and {card}'); exit 2
}
$remoteCommand = $remoteCommand.Replace('{dir}', $dir).Replace('{anchor}', $dir + '/anchor.md').Replace('{card}', $dir + '/card.md')
$remote = 'd=' + $dir + '; mkdir -p $d && tar -xf - -C $d && { ' + $remoteCommand + '; }; c=$?'
# Old staging folders go away on their own (after cleanup_after_hours); this never changes the exit code of the gate.
if ($null -ne $c.cleanup_after_hours) {
    $hours = [int]$c.cleanup_after_hours
    if ($hours -gt 0) {
        $remote += '; find ' + $workDir.TrimEnd('/') + " -maxdepth 1 -name 'spec-gate-*' -mmin +$($hours * 60) -exec rm -rf {} + 2>/dev/null"
    }
}
$remote += '; exit $c'

# The anchor and the card travel as they are: a tar of the two files, through the standard input of ssh.
$stage = Join-Path ([IO.Path]::GetTempPath()) ('gate-over-ssh-' + [guid]::NewGuid().ToString('N'))
$exitCode = -1
try {
    New-Item -ItemType Directory -Force -Path $stage | Out-Null
    Copy-Item -LiteralPath $Anchor -Destination (Join-Path $stage 'anchor.md')
    Copy-Item -LiteralPath $Card -Destination (Join-Path $stage 'card.md')
    $package = Join-Path $stage 'package.tar'
    $tarExe = Join-Path $env:SystemRoot 'System32\tar.exe'          # the tar of Windows: the one of Git reads C:\ as a remote host
    if (Test-Path -LiteralPath $tarExe) { & $tarExe -cf $package -C $stage anchor.md card.md }
    else { & tar.exe --force-local -cf $package -C $stage anchor.md card.md }
    if (-not (Test-Path -LiteralPath $package)) { [Console]::Error.WriteLine('gate-over-ssh: tar could not pack the files'); exit 1 }

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $sshExe = Join-Path $env:SystemRoot 'System32\OpenSSH\ssh.exe'   # ssh directly (without cmd: cmd reads a > of the remote command as a redirection)
    if (Test-Path -LiteralPath $sshExe) { $psi.FileName = $sshExe } else { $psi.FileName = 'ssh.exe' }
    $arguments = $sshOptions
    if (-not [string]::IsNullOrWhiteSpace($sshConfig)) { $arguments += ' -F "' + (From-Config $sshConfig) + '"' }
    $arguments += ' ' + $sshHost + ' -- "' + $remote + '"'
    $psi.Arguments = $arguments
    $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $psi.StandardOutputEncoding = $utf8
    $psi.StandardErrorEncoding = $utf8
    $p = [System.Diagnostics.Process]::Start($psi)
    try {
        $bytes = [IO.File]::ReadAllBytes($package)
        $p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
        $p.StandardInput.BaseStream.Flush()
    } catch { }                # if ssh already died (unknown destination, no key), the real complaint comes through its error output
    finally { try { $p.StandardInput.Close() } catch { } }
    $stdoutTask = $p.StandardOutput.ReadToEndAsync()
    $stderrTask = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit([int]$TimeoutSec * 1000)) {
        try { $p.Kill() } catch { }
        [Console]::Error.WriteLine("gate-over-ssh: the gate did not answer within $TimeoutSec seconds")
        $exitCode = -1
    }
    else {
        Write-Text $stdoutTask.Result
        $stderr = $stderrTask.Result
        if ($stderr) { [Console]::Error.WriteLine($stderr.Trim()) }
        $exitCode = $p.ExitCode
    }
}
catch {
    [Console]::Error.WriteLine('gate-over-ssh: ' + $_.Exception.Message)
    $exitCode = -1
}
finally { Remove-Item -LiteralPath $stage -Recurse -Force -ErrorAction SilentlyContinue }
exit $exitCode
