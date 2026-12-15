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
    $c = 1; if ($Mode -eq 'Gate') { $c = 2 } elseif ($Mode -eq 'Hook') { $c = 0 }
    $r = [pscustomobject]@{ ExitCode = $c; Stdout = ''; Stderr = "enesi-method check failed: $($_.Exception.Message)`n" }
}
if ($r.Stdout) { [Console]::Out.Write($r.Stdout) }
if ($r.Stderr) { [Console]::Error.Write($r.Stderr) }
exit $r.ExitCode
