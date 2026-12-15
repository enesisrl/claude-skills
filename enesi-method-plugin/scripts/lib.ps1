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
