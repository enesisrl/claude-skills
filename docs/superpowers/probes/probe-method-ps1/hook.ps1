param([string]$Form = '?')
$d = $env:TEMP; if (-not $d) { $d = $env:TMPDIR }; if (-not $d) { $d = '/tmp' }
$j = [Console]::In.ReadToEnd()
$ev = '?'; $tn = '-'
try { if ($j -match '"hook_event_name"\s*:\s*"([^"]+)"') { $ev = $Matches[1] }; if ($j -match '"tool_name"\s*:\s*"([^"]+)"') { $tn = $Matches[1] } } catch {}
Add-Content (Join-Path $d 'probe-ps1.log') "PS1 evt=$ev tool=$tn form=$Form ED=$($PSVersionTable.PSEdition) V=$($PSVersionTable.PSVersion) PD=$env:CLAUDE_PROJECT_DIR"
if ($j -match '"hook_event_name"\s*:\s*"PreToolUse"') { [Console]::Error.WriteLine("PROBE-PS1 BLOCCO form=$Form"); exit 2 }
