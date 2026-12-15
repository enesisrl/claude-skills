param([ValidateSet('Check', 'Hook', 'Gate', 'Detect', 'Profile')][string]$Mode = 'Check')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')

# stdin only in Gate/Profile: reading it from a console in Check/Hook would block.
$in = ''
if ($Mode -eq 'Gate' -or $Mode -eq 'Profile') { try { $in = [Console]::In.ReadToEnd() } catch { $in = '' } }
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
if ($Mode -eq 'Profile') {
    try {
        $path = Write-EnesiProfile $dir ($in | ConvertFrom-Json -ErrorAction Stop)
        Save-ProfileApproval $dir (Get-ClaudeHome)
        [Console]::Out.Write(("Profile written: $path`n" -replace '[^\x00-\x7F]', '?')); exit 0
    } catch { [Console]::Error.Write(("enesi-method profile failed: $($_.Exception.Message)`n" -replace '[^\x00-\x7F]', '?')); exit 1 }
}

try { $r = Invoke-EnesiCheck $Mode $in $dir }
catch {
    # Here the gate target was never recognized: fail open (Gate); Hook text goes to stdout, the only stream Claude sees.
    $m = "enesi-method check failed: $($_.Exception.Message)`n"
    if ($Mode -eq 'Hook') { $r = [pscustomobject]@{ ExitCode = 0; Stdout = "$m" + "Run /enesi-method:check.`n"; Stderr = '' } }
    elseif ($Mode -eq 'Gate') { $r = [pscustomobject]@{ ExitCode = 0; Stdout = ''; Stderr = $m } }
    else { $r = [pscustomobject]@{ ExitCode = 1; Stdout = ''; Stderr = $m } }
}
# Keep output ASCII even when an exception message is localized.
if ($r.Stdout) { [Console]::Out.Write(([string]$r.Stdout -replace '[^\x00-\x7F]', '?')) }
if ($r.Stderr) { [Console]::Error.Write(([string]$r.Stderr -replace '[^\x00-\x7F]', '?')) }
exit $r.ExitCode
