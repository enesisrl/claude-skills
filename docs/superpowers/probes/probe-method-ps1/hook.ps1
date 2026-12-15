param([string]$Form = '?')
$d = $env:TEMP; if (-not $d) { $d = $env:TMPDIR }; if (-not $d) { $d = '/tmp' }
$j = [Console]::In.ReadToEnd()
Add-Content (Join-Path $d 'probe-ps1.log') "PS1 form=$Form ED=$($PSVersionTable.PSEdition) V=$($PSVersionTable.PSVersion) PD=$env:CLAUDE_PROJECT_DIR"
if ($j -match '"hook_event_name"\s*:\s*"PreToolUse"') { [Console]::Error.WriteLine("PROBE-PS1 BLOCCO form=$Form"); exit 2 }
