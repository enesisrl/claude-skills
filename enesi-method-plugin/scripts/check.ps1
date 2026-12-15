param([ValidateSet('Check', 'Hook', 'Gate')][string]$Mode = 'Check')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib.ps1')

# stdin only in Gate: reading it from a console in Check/Hook would block.
$in = ''
if ($Mode -eq 'Gate') { try { $in = [Console]::In.ReadToEnd() } catch { $in = '' } }
$dir = $env:CLAUDE_PROJECT_DIR
if (-not $dir -and $in) { try { $dir = [string]($in | ConvertFrom-Json).cwd } catch { } }
if (-not $dir) { $dir = (Get-Location).Path }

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
