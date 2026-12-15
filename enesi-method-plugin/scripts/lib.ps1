# Pure logic for enesi-method. PowerShell 5.1 compatible, ASCII only.

function Get-NumericVersion([string]$v) {
    if ($v -match '^(\d+)\.(\d+)\.(\d+)') { return [version]("{0}.{1}.{2}" -f $Matches[1], $Matches[2], $Matches[3]) }
    return $null
}

function Test-PluginRule([object[]]$entries, [string]$id, [string]$min) {
    $problems = New-Object System.Collections.Generic.List[string]
    $mine = @(@($entries) | Where-Object { $_ -and $_.id -ceq $id })   # full id, never the bare name
    $minV = Get-NumericVersion $min
    if ($mine.Count -eq 0) {
        $problems.Add("$id : not installed")
    } else {
        if (-not (@($mine | Where-Object { $_.enabled -eq $true }).Count)) { $problems.Add("$id : not enabled") }
        foreach ($e in $mine) {
            $v = Get-NumericVersion ([string]$e.version)
            if ($null -eq $v) { $problems.Add("$id : unreadable version '$($e.version)' (scope $($e.scope)); treated as not compliant"); continue }
            if ($v -lt $minV) {
                $cmd = "claude plugin uninstall $id --scope $($e.scope)"
                if ($e.scope -ne 'user' -and $e.projectPath) { $cmd = "cd `"$($e.projectPath)`"; $cmd" }
                $problems.Add("$id : version $($e.version) is below $min (scope $($e.scope), path $($e.projectPath)); remove it with: $cmd")
            }
        }
    }
    return [pscustomobject]@{ Ok = ($problems.Count -eq 0); Problems = [string[]]$problems.ToArray() }
}

function Get-GateTarget([string]$hookInputJson, [string[]]$prefixes, [string[]]$exempt) {
    $res = { param($m, $n, $w) [pscustomobject]@{ IsMethod = $m; Name = $n; Warning = $w } }
    try { $d = $hookInputJson | ConvertFrom-Json -ErrorAction Stop } catch { return & $res $false '' "hook input is not valid JSON: $($_.Exception.Message)" }
    if ($null -eq $d) { return & $res $false '' 'hook input is empty' }
    $name = ''
    if ($d.hook_event_name -ceq 'PreToolUse' -and $d.tool_input) {
        if ($d.tool_name -ceq 'Skill') { $name = [string]$d.tool_input.skill }
        elseif ($d.tool_name -ceq 'Agent') { $name = [string]$d.tool_input.subagent_type }
    } elseif ($d.hook_event_name -ceq 'UserPromptExpansion') { $name = [string]$d.command_name }
    $isMethod = $false
    if ($name) {
        foreach ($p in $prefixes) { if ($p -and $name.StartsWith($p, [System.StringComparison]::Ordinal)) { $isMethod = $true } }
        if ($exempt -ccontains $name) { $isMethod = $false }
    }
    return & $res $isMethod $name ''
}

# ---- Facts collection -------------------------------------------------------

function ConvertTo-ArgString([string[]]$a) {
    $out = foreach ($x in @($a)) {
        if ($x -ne '' -and $x -notmatch '[\s"]') { $x; continue }
        # double the backslashes before a quote or at the end, then escape the quotes
        '"' + (($x -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"'
    }
    return ($out -join ' ')
}

# The only place that launches external programs. No 2>&1: it throws under 'Stop' in PS 5.1.
function Invoke-External([string]$file, [string[]]$arguments, [string]$workingDir, [int]$timeoutSec) {
    $res = { param($f, $t, $c, $o, $e) [pscustomobject]@{ Found = $f; TimedOut = $t; ExitCode = $c; Stdout = $o; Stderr = $e } }
    $cmd = Get-Command $file -CommandType Application, ExternalScript -ErrorAction SilentlyContinue | Select-Object -First 1
    $path = ''
    if ($cmd) { $path = [string]$cmd.Source } elseif (Test-Path -LiteralPath $file -PathType Leaf) { $path = (Resolve-Path -LiteralPath $file).Path }
    if (-not $path) { return & $res $false $false -1 '' '' }
    $argStr = ConvertTo-ArgString $arguments
    if ($path -like '*.ps1') {
        $exe = (Get-Process -Id $PID).Path
        $argStr = (ConvertTo-ArgString @('-NoProfile', '-File', $path)) + ' ' + $argStr
    } elseif ($path -match '\.(cmd|bat)$') {   # untested: needs Windows
        $exe = 'cmd.exe'; $argStr = '/c "' + (ConvertTo-ArgString @($path)) + ' ' + $argStr + '"'
    } else { $exe = $path }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe; $psi.Arguments = $argStr
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    if ($workingDir) { $psi.WorkingDirectory = $workingDir }
    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    try { $null = $p.Start() } catch { return & $res $false $false -1 '' $_.Exception.Message }
    $so = $p.StandardOutput.ReadToEndAsync(); $se = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit($timeoutSec * 1000)) {
        try { $p.Kill() } catch { }
        return & $res $true $true -1 '' ''
    }
    # A grandchild may keep the pipes open after the child exits: bound the wait for EOF.
    if (-not [Threading.Tasks.Task]::WaitAll(@($so, $se), 2000)) {
        $o = ''; $e = ''; if ($so.IsCompleted) { $o = $so.Result }; if ($se.IsCompleted) { $e = $se.Result }
        return & $res $true $true $p.ExitCode $o $e
    }
    return & $res $true $false $p.ExitCode $so.Result $se.Result
}

function Get-ClaudeHome() {
    if ($env:CLAUDE_CONFIG_DIR) { return $env:CLAUDE_CONFIG_DIR }
    $h = $env:USERPROFILE; if (-not $h) { $h = $HOME }
    return (Join-Path $h '.claude')
}

# The native installer puts claude in ~/.local/bin without touching PATH.
function Resolve-ClaudeExe([string]$homeDir, [string]$name = 'claude') {
    if (Get-Command $name -CommandType Application, ExternalScript -ErrorAction SilentlyContinue) { return $name }
    foreach ($n in @("$name.exe", $name)) {
        $f = Join-Path (Join-Path (Join-Path $homeDir '.local') 'bin') $n
        if (Test-Path -LiteralPath $f -PathType Leaf) { return $f }
    }
    return $name
}

function Get-PluginEntries([string]$projectDir, [scriptblock]$runner = ${function:Invoke-External}) {
    $h = $env:USERPROFILE; if (-not $h) { $h = $HOME }
    $r = & $runner (Resolve-ClaudeExe $h) @('plugin', 'list', '--json') $projectDir 20
    if (-not $r.Found) { throw 'claude not found' }
    if ($r.TimedOut) { throw 'claude plugin list timed out' }
    if ($r.ExitCode -ne 0) { throw "claude plugin list failed (exit $($r.ExitCode)): $($r.Stderr)" }
    try { $j = $r.Stdout | ConvertFrom-Json -ErrorAction Stop } catch { throw "claude plugin list returned invalid JSON: $($_.Exception.Message)" }
    return @($j | ForEach-Object { $_ })   # callers wrap in @(): the pipeline unrolls the array
}

function Test-Graphify([string]$claudeHome, [scriptblock]$runner = ${function:Invoke-External}) {
    $problems = New-Object System.Collections.Generic.List[string]
    $warnings = New-Object System.Collections.Generic.List[string]
    $r = & $runner 'graphify' @('--version') '' 10
    if (-not $r.Found) { $problems.Add('graphify not found') }
    elseif ($r.TimedOut) { $problems.Add('graphify --version timed out') }
    elseif ($r.ExitCode -ne 0) { $problems.Add("graphify --version failed (exit $($r.ExitCode))") }
    elseif ($r.Stderr -match 'warning: skill is from graphify') { $warnings.Add('graphify skill is out of date: run uv tool upgrade graphifyy') }
    $skill = Join-Path (Join-Path (Join-Path $claudeHome 'skills') 'graphify') 'SKILL.md'
    if (-not (Test-Path -LiteralPath $skill -PathType Leaf)) { $problems.Add("graphify skill missing ($skill)") }
    return [pscustomobject]@{ Ok = ($problems.Count -eq 0); Problems = [string[]]$problems.ToArray(); Warnings = [string[]]$warnings.ToArray() }
}
