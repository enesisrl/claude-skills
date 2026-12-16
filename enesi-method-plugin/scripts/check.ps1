param([ValidateSet('Check', 'Hook', 'Gate', 'Detect', 'Profile', 'Secret', 'Delivery', 'Verify', 'Cleanup', 'Deck', 'Design', 'Status')][string]$Mode = 'Check', [string]$Base = '', [string]$Check = '', [string]$Dir = '', [string]$Card = '', [string]$CommentFile = '', [string]$ToStack = '')
$targetDir = $Dir   # $dir below is the project root (variable names are case-insensitive)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')

# stdin only in Gate/Profile/Secret: reading it from a console in Check/Hook would block.
# Pipeline first ('json' | & check.ps1 in the PowerShell tool), then the process stdin (hooks, bash heredoc).
# $input is read by name: a literal $input in the script makes 'pwsh -File' wait for stdin EOF in every mode.
$in = ''
if ($Mode -eq 'Gate' -or $Mode -eq 'Profile' -or $Mode -eq 'Secret') {
    $in = (@($ExecutionContext.SessionState.PSVariable.GetValue('input')) -join "`n")
    # Secret typed in a terminal (nothing piped): ask instead of waiting silently for stdin; the password is never echoed.
    if (-not $in -and $Mode -eq 'Secret' -and -not [Console]::IsInputRedirected) {
        $u = Read-Host 'Nextcloud user'
        $ss = Read-Host 'Nextcloud app password' -AsSecureString
        $bs = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($ss)   # PtrToStringBSTR: PtrToStringAuto is UTF-8 on Mac/Linux
        try { $pw = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bs) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bs) }
        $in = ConvertTo-Json -Compress -InputObject @{ deck = @{ user = $u; app_password = $pw } }
    }
    if (-not $in) { try { $in = [Console]::In.ReadToEnd() } catch { $in = '' } }
}
$dir = $env:CLAUDE_PROJECT_DIR
if (-not $dir -and $in -and $Mode -eq 'Gate') { try { $dir = [string]($in | ConvertFrom-Json).cwd } catch { } }
if (-not $dir) { $dir = (Get-Location).Path }

if ($Mode -eq 'Detect') {
    try {
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) { throw "root not found: $dir" }
        $json = (Get-SiteInfo $dir | ConvertTo-Json -Depth 8) + "`n"
        $b = (New-Object Text.UTF8Encoding $false).GetBytes($json)
        $o = [Console]::OpenStandardOutput(); $o.Write($b, 0, $b.Length); $o.Flush()
        exit 0
    } catch { [Console]::Error.Write(("enesi-method detect failed: $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 1 }
}
if ($Mode -eq 'Design') {   # read-only, for /enesi-method:progetta
    try {
        $b = (New-Object Text.UTF8Encoding $false).GetBytes((ConvertTo-Json -InputObject (Get-DesignState $dir (Get-ClaudeHome)) -Depth 4) + "`n")
        $o = [Console]::OpenStandardOutput(); $o.Write($b, 0, $b.Length); $o.Flush(); exit 0
    } catch { [Console]::Error.Write(("enesi-method design failed: $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 1 }
}
if ($Mode -eq 'Status') {   # working tree check after Verify: exit 0 clean, 1 changes (listed), 3 not inside a git repository or git error
    try {
        $r = Invoke-External 'git' @('--no-optional-locks', '-c', 'core.quotepath=off', 'status', '--porcelain') $dir 180 @{ LC_ALL = 'C' }
        if (-not $r.Found) { [Console]::Error.Write("enesi-method status failed: git not found`n"); exit 3 }
        if ($r.TimedOut -or $r.ExitCode -ne 0) { $why = [string]$r.Stderr; if ($r.TimedOut) { $why = 'git timed out' }; [Console]::Error.Write(("enesi-method status failed: $why`n" -replace '[^\x00-\x7F]', '?')); exit 3 }
        $out = ([string]$r.Stdout).TrimEnd()
        if (-not $out) { [Console]::Out.Write("clean`n"); exit 0 }
        [Console]::Out.Write(("changes:`n$out`n" -replace '[^\x00-\x7F]', '?')); exit 1
    } catch { [Console]::Error.Write(("enesi-method status failed: $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 3 }
}
if ($Mode -eq 'Delivery') {
    try {
        $st = Get-DeliveryState $dir $null '' $Base
        $written = @(); if ($st.DiffDir) { try { $written = Write-DeliveryFiles $st } catch { try { $null = Remove-DeliveryDir $st.DiffDir $dir } catch { }; throw } }
        $b = (New-Object Text.UTF8Encoding $false).GetBytes((ConvertTo-Json -InputObject (Get-DeliveryCompact $st $written) -Depth 4) + "`n")
        $o = [Console]::OpenStandardOutput(); $o.Write($b, 0, $b.Length); $o.Flush()
        if ($st.Ok) { exit 0 } else { exit 1 }
    } catch { [Console]::Error.Write(("enesi-method delivery failed: $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 1 }
}
if ($Mode -eq 'Cleanup') {
    try {
        if ($targetDir) { $null = Remove-DeliveryDir $targetDir $dir; [Console]::Out.Write("Cleanup done`n") }
        else { $n = Remove-AllDeliveryDirs $dir; [Console]::Out.Write("Cleanup done: $n removed`n") }
        exit 0
    }
    catch { [Console]::Error.Write(("enesi-method $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 1 }
}
if ($Mode -eq 'Deck') {
    try { $m = Invoke-DeckAction $dir (Get-ClaudeHome) $Card $CommentFile $ToStack $null; [Console]::Out.Write(("$m`n" -replace '[^\x00-\x7F]', '?')); exit 0 }
    catch { [Console]::Error.Write(("enesi-method deck failed: $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 1 }
}
if ($Mode -eq 'Verify') {
    try {
        $r = Invoke-ProfileCheck $dir $Check $null ''
        $line = "check=$($r.Check) status=$($r.Status) required=$(([string]$r.Required).ToLowerInvariant()) exit=$($r.ExitCode) seconds=$($r.Seconds.ToString([Globalization.CultureInfo]::InvariantCulture))`n"
        $t = ''; if ($r.Tail) { $t = $r.Tail + "`n" }
        [Console]::Out.Write(($line + $t -replace '[^\x00-\x7F]', '?')); exit $r.ExitCode
    } catch { [Console]::Error.Write(("enesi-method verify failed: $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 1 }
}
if ($Mode -eq 'Profile') {
    try {
        $path = Write-EnesiProfile $dir ($in | ConvertFrom-Json -ErrorAction Stop)
        Save-ProfileApproval $dir (Get-ClaudeHome)
        [Console]::Out.Write(("Profile written: $path`n" -replace '[^\x00-\x7F]', '?')); exit 0
    } catch { [Console]::Error.Write(("enesi-method profile failed: $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 1 }
}

if ($Mode -eq 'Secret') {
    # Messages never include the input: it holds the password.
    $deck = $null; try { $deck = ($in | ConvertFrom-Json -ErrorAction Stop).deck } catch { }
    if ($null -eq $deck -or -not ($deck.user -is [string] -and $deck.user) -or -not ($deck.app_password -is [string] -and $deck.app_password)) {
        [Console]::Error.Write("enesi-method secret failed: expected {`"deck`":{`"user`":`"...`",`"app_password`":`"...`"}} on stdin.`n"); exit 1
    }
    try {
        Save-LocalSecret $dir (Get-ClaudeHome) 'deck' ([pscustomobject]@{ user = $deck.user; app_password = $deck.app_password })
        [Console]::Out.Write(("Secret saved: deck credentials for $dir`n" -replace '[^\x00-\x7F]', '?')); exit 0
    } catch { [Console]::Error.Write(("enesi-method secret failed: $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 1 }
}

try { $r = Invoke-EnesiCheck $Mode $in $dir }
catch {
    # Here the gate target was never recognized: fail open (Gate); Hook text goes to stdout, the only stream Claude sees.
    $m = "enesi-method check failed: $($_.Exception.Message)`n"
    if ($Mode -eq 'Hook') {
        $n = Get-OnboardingNotice $dir (Get-ClaudeHome); if ($n) { $n += "`n" }
        $r = [pscustomobject]@{ ExitCode = 0; Stdout = "$m" + "Run /enesi-method:check.`n" + $n; Stderr = '' }
    }
    elseif ($Mode -eq 'Gate') { $r = [pscustomobject]@{ ExitCode = 0; Stdout = ''; Stderr = $m } }
    else { $r = [pscustomobject]@{ ExitCode = 1; Stdout = ''; Stderr = $m } }
}
# Keep output ASCII even when an exception message is localized.
if ($r.Stdout) { [Console]::Out.Write(([string]$r.Stdout -replace '[^\x00-\x7F]', '?')) }
# Gate stderr is read by Claude Code as UTF-8 (the user-facing Italian message has accents): write the bytes, never the console code page.
if ($r.Stderr -and $Mode -eq 'Gate') { $b = (New-Object Text.UTF8Encoding $false).GetBytes([string]$r.Stderr); $o = [Console]::OpenStandardError(); $o.Write($b, 0, $b.Length); $o.Flush() }
elseif ($r.Stderr) { [Console]::Error.Write(([string]$r.Stderr -replace '[^\x00-\x7F]', '?')) }
exit $r.ExitCode
