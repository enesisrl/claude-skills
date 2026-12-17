# Pure logic for enesi-method. PowerShell 5.1 compatible, ASCII only.
$script:LibDir = $PSScriptRoot

function Get-NumericVersion([string]$v) {
    if ($v -match '^(\d+)\.(\d+)\.(\d+)') { return [version]("{0}.{1}.{2}" -f $Matches[1], $Matches[2], $Matches[3]) }
    return $null
}

function Test-PluginRule([object[]]$entries, [string]$id, [string]$min) {
    $problems = New-Object System.Collections.Generic.List[string]
    $mine = @(@($entries) | Where-Object { $_ -and $_.id -ceq $id })   # full id, never the bare name
    $minV = Get-NumericVersion $min
    if ($null -eq $minV) { throw "requirements.json: unparseable min version '$min' for $id" }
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

# One line per installed copy (any scope, enabled or not) of an obsolete plugin; never a problem, only a warning.
function Get-ObsoleteWarnings([object[]]$entries, [object[]]$obsolete) {
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($o in @($obsolete)) {
        if (-not $o) { continue }
        foreach ($e in @(@($entries) | Where-Object { $_ -and $_.id -ceq $o.id })) {
            $cmd = "claude plugin uninstall $($o.id) --scope $($e.scope)"
            if ($e.scope -ne 'user' -and $e.projectPath) { $cmd = "cd `"$($e.projectPath)`"; $cmd" }
            $out.Add("$($o.id) : obsolete ($($o.why)); remove it with: $cmd")
        }
    }
    return [string[]]$out.ToArray()
}

# A requirement problem (English, for Claude) rewritten in Italian for the developer; unknown text is returned unchanged.
# Non-ASCII letters are built with [char] so this file stays ASCII.
function Get-UserProblem([string]$p, [hashtable]$labels) {
    $lbl = { param($id) if ($labels -and $labels.ContainsKey($id)) { $labels[$id] } else { $id } }
    if ($p -cmatch '^(\S+) : not installed\z') { return "$(& $lbl $Matches[1]): non installato" }
    if ($p -cmatch '^(\S+) : not enabled\z') { return "$(& $lbl $Matches[1]): installato ma disattivato (attivalo con: claude plugin enable $($Matches[1]))" }
    if ($p -cmatch '^(\S+) : version (\S+) is below (\S+) \(scope [^)]*\); remove it with: (.+)\z') {
        return "$(& $lbl $Matches[1]): copia vecchia (versione $($Matches[2]), serve almeno $($Matches[3])); rimuovila con:`n      $($Matches[4])"
    }
    if ($p -cmatch "^(\S+) : unreadable version") { return "$(& $lbl $Matches[1]): versione non leggibile, reinstallalo" }
    if ($p -ceq 'graphify not found') { return 'Graphify: non installato' }
    if ($p -clike 'graphify skill missing*') { return 'Graphify: manca la skill (lancia: graphify install)' }
    if ($p -clike 'graphify --version*') { return "Graphify: il comando graphify non risponde ($p)" }
    if ($p -clike 'cannot read the plugin list*') { return "Non riesco a leggere l'elenco dei plugin di Claude Code: $($p.Substring(28).TrimStart(':', ' '))" }
    return $p
}

function Get-GateTarget([string]$hookInputJson, [string[]]$prefixes, [string[]]$exempt) {
    $res = { param($m, $n, $w) [pscustomobject]@{ IsMethod = $m; Name = $n; Warning = $w; Event = $ev } }
    $ev = ''
    try { $d = $hookInputJson | ConvertFrom-Json -ErrorAction Stop } catch { return & $res $false '' "hook input is not valid JSON: $($_.Exception.Message)" }
    if ($null -eq $d) { return & $res $false '' 'hook input is empty' }
    $ev = [string]$d.hook_event_name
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

# Kills the process and its descendants. Unix: process groups would kill pwsh itself, so walk pgrep -P first.
function Stop-ProcessTree($p) {
    $ErrorActionPreference = 'Continue'
    try {
        if ((Get-CurrentOs) -eq 'windows') { $null = & taskkill.exe /T /F /PID $p.Id 2>$null }
        else {
            $all = New-Object System.Collections.Generic.List[string]
            $queue = New-Object System.Collections.Generic.Queue[string]; $queue.Enqueue([string]$p.Id)
            while ($queue.Count -gt 0) {
                foreach ($k in @(& pgrep -P $queue.Dequeue() 2>$null)) { if ($k) { $all.Add([string]$k); $queue.Enqueue([string]$k) } }
            }
            foreach ($k in $all) { $null = & kill -TERM $k 2>$null }
            for ($i = 0; $i -lt 10; $i++) {   # up to 1 s for TERM, then KILL whatever ignored it
                $left = @($all | Where-Object { Get-Process -Id ([int]$_) -ErrorAction SilentlyContinue }); if ($left.Count -eq 0) { break }
                Start-Sleep -Milliseconds 100
            }
            foreach ($k in $left) { $null = & kill -KILL $k 2>$null }
        }
    } catch { }
    try { $p.Kill() } catch { }
}

# The only place that launches external programs. No 2>&1: it throws under 'Stop' in PS 5.1.
# $envVars: extra variables for the child only (ProcessStartInfo.EnvironmentVariables exists on 5.1 and 7).
function Invoke-External([string]$file, [string[]]$arguments, [string]$workingDir, [int]$timeoutSec, [hashtable]$envVars = $null) {
    $res = { param($f, $t, $c, $o, $e) [pscustomobject]@{ Found = $f; TimedOut = $t; ExitCode = $c; Stdout = $o; Stderr = $e } }
    $cmd = Get-Command $file -CommandType Application, ExternalScript -ErrorAction SilentlyContinue | Select-Object -First 1
    $path = ''
    if ($cmd) { $path = [string]$cmd.Source } elseif ([IO.Path]::IsPathRooted($file) -and (Test-Path -LiteralPath $file -PathType Leaf)) { $path = (Resolve-Path -LiteralPath $file).Path }
    if (-not $path) { return & $res $false $false -1 '' '' }
    $argStr = ConvertTo-ArgString $arguments
    if ($path -like '*.ps1') {
        $exe = (Get-Process -Id $PID).Path
        $argStr = (ConvertTo-ArgString @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $path)) + ' ' + $argStr
    } elseif ($path -match '\.(cmd|bat)$') {
        $exe = 'cmd.exe'; $argStr = '/c "' + (ConvertTo-ArgString @($path)) + ' ' + $argStr + '"'
    } else { $exe = $path }
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe; $psi.Arguments = $argStr
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true; $psi.RedirectStandardInput = $true
    $utf8 = New-Object Text.UTF8Encoding $false; $psi.StandardOutputEncoding = $utf8; $psi.StandardErrorEncoding = $utf8   # 5.1 would use the OEM code page: garbles git's UTF-8 names
    if ($workingDir) { $psi.WorkingDirectory = $workingDir }
    if ($envVars) { foreach ($k in $envVars.Keys) { $psi.EnvironmentVariables[[string]$k] = [string]$envVars[$k] } }
    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    try { $null = $p.Start() } catch { return & $res $false $false -1 '' $_.Exception.Message }
    try { $p.StandardInput.Close() } catch { }   # the child must never wait for input
    $so = $p.StandardOutput.ReadToEndAsync(); $se = $p.StandardError.ReadToEndAsync()
    $text = { param($t) if ($t.Status -eq 'RanToCompletion') { $t.Result } else { '' } }   # a faulted read never throws out of here
    # WaitAll throws only once every task has ended (one faulted): that is not a timeout.
    $drained = { try { [Threading.Tasks.Task]::WaitAll(@($so, $se), 2000) } catch { $true } }
    if (-not $p.WaitForExit($timeoutSec * 1000)) {
        Stop-ProcessTree $p
        $null = & $drained
        return & $res $true $true -1 (& $text $so) (& $text $se)
    }
    # A grandchild may keep the pipes open after the child exits: bound the wait for EOF.
    $ok = & $drained
    return & $res $true (-not $ok) $p.ExitCode (& $text $so) (& $text $se)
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

# ---- Modes ------------------------------------------------------------------

function Get-CurrentOs() {
    # $IsWindows exists only in PowerShell 6+; without it this is Windows PowerShell 5.1.
    if (-not (Get-Variable -Name IsWindows -ErrorAction SilentlyContinue)) { return 'windows' }
    if ($IsWindows) { return 'windows' }
    return 'mac'
}

function Get-InstallCommands($install, [string]$os) {
    if ($null -eq $install) { return @() }
    return @(@($install.all) + @($install.$os) | Where-Object { $_ })
}

function Test-RecommendedPresent($item, [object[]]$entries, [string]$claudeHome, [scriptblock]$runner) {
    if ($item.kind -eq 'command') {
        $parts = @(([string]$item.detect) -split ' ')
        $r = & $runner $parts[0] @($parts | Select-Object -Skip 1) '' 10
        return [bool]($r.Found -and -not $r.TimedOut -and $r.ExitCode -eq 0)
    }
    if (@(@($entries) | Where-Object { $_ -and $_.enabled -eq $true -and ([string]$_.id) -like "$($item.name)@*" }).Count) { return $true }
    if ($item.kind -eq 'plugin-or-skill') {
        return (Test-Path -LiteralPath (Join-Path (Join-Path (Join-Path $claudeHome 'skills') $item.name) 'SKILL.md') -PathType Leaf)
    }
    return $false
}

function Invoke-EnesiCheck([string]$mode, [string]$hookInput, [string]$projectDir,
        [scriptblock]$runner = ${function:Invoke-External}, [string]$claudeHome = (Get-ClaudeHome), [string]$os = (Get-CurrentOs)) {
    $res = { param($c, $o, $e) [pscustomobject]@{ ExitCode = $c; Stdout = $o; Stderr = $e } }
    $req = [IO.File]::ReadAllText((Join-Path (Split-Path -Parent $script:LibDir) 'requirements.json')).TrimStart([char]0xFEFF) | ConvertFrom-Json
    $nl = "`n"
    $target = $null
    if ($mode -eq 'Gate') {
        $target = Get-GateTarget $hookInput @($req.gate.prefixes) @($req.gate.exempt)
        if ($target.Warning) { return & $res 0 '' "enesi-method gate: $($target.Warning); not blocking.$nl" }
        if (-not $target.IsMethod) { return & $res 0 '' '' }
    }
    try {
        $problems = New-Object System.Collections.Generic.List[string]
        $warnings = New-Object System.Collections.Generic.List[string]
        $cmds = New-Object System.Collections.Generic.List[string]
        $obsolete = New-Object System.Collections.Generic.List[string]   # the only warnings the Hook prints
        $entries = @(); $listFailed = $false
        try { $entries = @(Get-PluginEntries $projectDir $runner) }
        catch { $listFailed = $true; $problems.Add("cannot read the plugin list: $($_.Exception.Message)") }
        if (-not $listFailed) { foreach ($x in (Get-ObsoleteWarnings $entries @($req.obsolete))) { $warnings.Add($x); $obsolete.Add($x) } }
        if ($problems.Count -eq 0) {
            foreach ($p in $req.plugins) {
                $t = Test-PluginRule $entries $p.id $p.min
                if (-not $t.Ok) { foreach ($x in $t.Problems) { $problems.Add($x) }; foreach ($c in (Get-InstallCommands $p.install $os)) { $cmds.Add($c) } }
            }
        }
        # Conditional rules: stack from the approved-shape profile if valid, else from detection.
        $site = Get-SiteInfo $projectDir
        $stack = $site.Stack
        $pf = Read-JsonFile (Join-Path $projectDir '.enesi/progetto.json') (New-Object System.Collections.Generic.List[string])
        # A profile from a newer plugin (unknown keys) fails validation here and falls back to detection.
        if ($pf -and @(Test-EnesiProfile $pf).Count -eq 0) { $stack = [string]$pf.stack }
        if (-not $listFailed) {
            foreach ($c in @($req.conditional)) {
                if (-not $c -or $c.when_stack -cne $stack) { continue }
                if ($target -and @($c.not_for) -ccontains $target.Name) { continue }
                $t = Test-PluginRule $entries $c.id $c.min
                if (-not $t.Ok) { foreach ($x in $t.Problems) { $problems.Add($x) }; foreach ($x in (Get-InstallCommands $c.install $os)) { $cmds.Add($x) } }
            }
        }
        $g = Test-Graphify $claudeHome $runner
        if (-not $g.Ok) { foreach ($x in $g.Problems) { $problems.Add($x) }; foreach ($c in (Get-InstallCommands $req.graphify.install $os)) { $cmds.Add($c) } }
        foreach ($x in $g.Warnings) { $warnings.Add($x) }
        $ok = ($problems.Count -eq 0)

        $lines = New-Object System.Collections.Generic.List[string]
        if (-not $ok) {
            $lines.Add('enesi-method requirements are NOT met:')
            foreach ($x in $problems) { $lines.Add("  - $x") }
            if ($cmds.Count) {
                $lines.Add('Install commands for this system:')
                foreach ($c in ($cmds | Select-Object -Unique)) { $lines.Add("  $c") }
                $lines.Add('Show these commands to the user and do not run these commands yourself.')
            }
        }
        if ($mode -eq 'Hook') {
            if ($listFailed) { $lines.Add('Run /enesi-method:check for details.') }
            $out = ''; if (-not $ok) { $out = ($lines -join $nl) + $nl }
            foreach ($x in $obsolete) { $out += "enesi-method warning: $x$nl" }
            # Requirement problems with commands already carry this line.
            if (@($obsolete).Count -and -not (-not $ok -and $cmds.Count)) { $out += "Show these commands to the user and do not run these commands yourself.$nl" }
            $n = Get-OnboardingNotice $projectDir $claudeHome; if ($n) { $out += $n + $nl }
            return & $res 0 $out ''
        }
        if ($mode -eq 'Gate') {
            if (-not $ok -and $target.Event -ceq 'UserPromptExpansion') {   # typed by the developer: the text goes straight to them
                $labels = @{}; foreach ($x in @(@($req.plugins) + @($req.conditional))) { if ($x -and $x.label) { $labels[[string]$x.id] = [string]$x.label } }
                $e = [string][char]0xE8
                $u = New-Object System.Collections.Generic.List[string]
                $u.Add("Il metodo Enesi non $e ancora pronto su questa macchina: /$($target.Name) resta bloccato finch$($([string][char]0xE9)) mancano i requisiti.")
                $u.Add(''); $u.Add('Cosa manca:')
                foreach ($x in $problems) { $u.Add("  - $(Get-UserProblem $x $labels)") }
                if ($cmds.Count) {
                    $u.Add(''); $u.Add('Comandi da lanciare nel terminale (fuori da Claude Code):')
                    foreach ($c in ($cmds | Select-Object -Unique)) { $u.Add("  $c") }
                }
                $u.Add(''); $u.Add("Poi riavvia Claude Code e riprova. Il riepilogo completo $e in /enesi-method:check.")
                return & $res 2 '' (($u -join $nl) + $nl)
            }
            if (-not $ok) { return & $res 2 '' ("enesi-method blocked $($target.Name): requirements not met. Run /enesi-method:check for details.$nl" + ($lines -join $nl) + $nl) }
            $w = ''; if ($warnings.Count) { $w = (@($warnings | ForEach-Object { "enesi-method warning: $_" }) -join $nl) + $nl }
            return & $res 0 '' $w
        }
        # Check
        if ($ok) { $lines.Add('enesi-method requirements: OK') }
        foreach ($x in $warnings) { $lines.Add("Warning: $x") }
        $rec = New-Object System.Collections.Generic.List[string]
        foreach ($item in $req.recommended) {
            if (Test-RecommendedPresent $item $entries $claudeHome $runner) { continue }
            if ($listFailed -and $item.kind -ne 'command') { $rec.Add("  - $($item.name): not verifiable (plugin list unavailable)"); continue }
            $head = "  - $($item.name): $($item.why)"
            if ($item.needs) { $head += " (needs $($item.needs))" }
            $rec.Add($head)
            if ($item.note) { $rec.Add("      note: $($item.note)") }
            if ($os -eq 'windows' -and $item.windows -is [string]) { $rec.Add("      note: $($item.windows)") }
            foreach ($c in (Get-InstallCommands $item.install $os)) { $rec.Add("      $c") }
        }
        if ($rec.Count) { $lines.Add(''); $lines.Add('Recommended (optional):'); foreach ($x in $rec) { $lines.Add($x) } }
        $code = 1; if ($ok) { $code = 0 }
        return & $res $code (($lines -join $nl) + $nl) ''
    } catch {
        if ($mode -eq 'Gate') { return & $res 2 '' "enesi-method blocked $($target.Name): check failed ($($_.Exception.Message)). Run /enesi-method:check.$nl" }
        if ($mode -eq 'Hook') {
            $out = "enesi-method could not verify requirements: $($_.Exception.Message). Run /enesi-method:check.$nl"
            $n = Get-OnboardingNotice $projectDir $claudeHome; if ($n) { $out += $n + $nl }
            return & $res 0 $out ''
        }
        return & $res 1 '' "enesi-method check failed: $($_.Exception.Message)$nl"
    }
}

# Startup notice for the Hook; never throws.
function Get-OnboardingNotice([string]$projectDir, [string]$claudeHome) {
    try {
        if (-not (Test-Path -LiteralPath (Join-Path $projectDir '.enesi/progetto.json'))) {
            if (Test-Path -LiteralPath (Join-Path $projectDir '.git')) { return 'This project is not onboarded: run /enesi-method:onboarding.' }
            return ''
        }
        if (-not (Test-ProfileApproved $projectDir $claudeHome)) {
            return "The project profile .enesi/progetto.json is new or changed and not approved on this machine: run /enesi-method:onboarding and choose 'configura questa macchina'."
        }
    } catch { }
    return ''
}

# ---- Site detection (onboarding) --------------------------------------------

# Returns the parsed JSON, or $null (with a warning added) when missing/invalid. BOM tolerated.
function Read-JsonFile([string]$path, $warnings) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    try { return ([IO.File]::ReadAllText($path).TrimStart([char]0xFEFF) | ConvertFrom-Json -ErrorAction Stop) }
    catch { $warnings.Add("cannot read $path : $($_.Exception.Message)"); return $null }
}

# composer.lock is read as text: real locks can hold keys that differ only by case, which ConvertFrom-Json rejects.
function Read-LockText([string]$appDir) {
    $p = Join-Path $appDir 'composer.lock'
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { return '' }
    try { return [IO.File]::ReadAllText($p) } catch { return '' }
}

function Get-LaravelVersion([string]$appDir) {
    if ((Read-LockText $appDir) -match '"name":\s*"laravel/framework",\s*"version":\s*"v?([^"]+)"') { return $Matches[1] }
    return $null
}

function Get-SiteInfo([string]$root) {
    $warn = New-Object System.Collections.Generic.List[string]
    if (-not (Test-Path -LiteralPath $root -PathType Container)) {
        $warn.Add("root not found: $root")
        return [pscustomobject]@{ Stack = 'other'; RootApp = '.'; IsNew = $false; HasGit = $false; HasProfile = $false; LaravelVersion = $null
            Boost = [pscustomobject]@{ Installed = $false; RootConfigured = $false }
            Candidates = [pscustomobject]@{ test = $null; format = $null; static = $null; build = $null; audit = $null }; TrackerHint = $null; Warnings = [string[]]$warn.ToArray() }
    }
    $has = { param($rel) Test-Path -LiteralPath (Join-Path $root $rel) }
    $stack = 'other'; $app = '.'
    if (& $has 'private/artisan') {
        $cj = Read-JsonFile (Join-Path $root 'private/composer.json') $warn
        if ($cj -and $cj.require -and $cj.require.PSObject.Properties['enesisrl/laravel-master-core']) { $stack = 'master-laravel'; $app = 'private' }
    }
    if ($stack -eq 'other') {
        if (& $has 'artisan') { $stack = 'laravel' }
        elseif (& $has 'admin/config.inc') { $stack = 'master-legacy' }
    }
    $appDir = if ($app -eq '.') { $root } else { Join-Path $root $app }
    if ($app -eq '.') { $null = Read-JsonFile (Join-Path $root 'composer.json') $warn }   # surfaces an invalid file
    $isLaravel = ($stack -eq 'laravel' -or $stack -eq 'master-laravel')
    $cand = [ordered]@{ test = $null; format = $null; static = $null; build = $null; audit = $null }
    $mk = { param($cmd, $cwd, $req) [pscustomobject]@{ cmd = [string[]]$cmd; cwd = $cwd; required = $req } }
    if ($isLaravel) {
        $cand.test = & $mk @('{php}', 'artisan', 'test') $app $true
        $cand.audit = & $mk @('{composer}', 'audit') $app $true
        if (Test-Path -LiteralPath (Join-Path $appDir 'vendor/bin/pint')) { $cand.format = & $mk @('{php}', 'vendor/bin/pint', '--test') $app $false }
        else { $warn.Add('pint not found: no format check proposed') }
        if ((Test-Path -LiteralPath (Join-Path $appDir 'phpstan.neon')) -or (Test-Path -LiteralPath (Join-Path $appDir 'phpstan.neon.dist'))) {
            $cand.static = & $mk @('{php}', 'vendor/bin/phpstan', 'analyse') $app $false
        }
    }
    $pkg = Read-JsonFile (Join-Path $appDir 'package.json') $warn
    if ($pkg -and $pkg.scripts) {
        if ($pkg.scripts.build) { $cand.build = & $mk @('{npm}', 'run', 'build') $app $false }
        $t = [string]$pkg.scripts.test
        if (-not $isLaravel -and $t -and $t -notmatch 'no test specified') { $cand.test = & $mk @('{npm}', 'test') $app $true }
    }
    $boost = [pscustomobject]@{ Installed = $false; RootConfigured = $false }
    $boost.Installed = ((Read-LockText $appDir) -match '"name":\s*"laravel/boost"')
    $bp = Join-Path $appDir 'config/boost.php'
    if (Test-Path -LiteralPath $bp -PathType Leaf) {
        try {
            $txt = [IO.File]::ReadAllText($bp)
            # Boost appends skills_path to private/, so only the relative '../.claude/skills' is right
            $boost.RootConfigured = (([regex]::Matches($txt, 'dirname\(base_path\(\)\)').Count -ge 2) -and ($txt -match "skills_path'\s*=>\s*['""]\.\./\.claude/skills"))
        } catch { $warn.Add("cannot read $bp : $($_.Exception.Message)") }
    }
    # new = no code markers in the root nor in private/
    $isNew = $true
    foreach ($dir in @($root, (Join-Path $root 'private'))) {
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) { continue }
        foreach ($f in @(Get-ChildItem -LiteralPath $dir -File -Force -ErrorAction SilentlyContinue)) {
            if ($f.Name -like '*.php' -or @('package.json', 'composer.json', 'artisan') -ccontains $f.Name) { $isNew = $false }
        }
    }
    # origin on github.com (https or ssh) suggests a GitHub tracker; null otherwise
    $hint = $null
    $gc = Join-Path $root '.git/config'
    if (Test-Path -LiteralPath $gc -PathType Leaf) {
        $gtxt = ''; try { $gtxt = [IO.File]::ReadAllText($gc) } catch { $warn.Add("cannot read $gc : $($_.Exception.Message)") }
        $m = [regex]::Match($gtxt, '(?ms)^\[remote "origin"\][^\[]*?^\s*url\s*=\s*(\S+)')
        if ($m.Success -and $m.Groups[1].Value -match '^(?:https?://|ssh://git@|git@)github\.com[:/]([^/\s]+/[^/\s]+?)(?:\.git)?/?$') {
            $hint = [pscustomobject]@{ type = 'github'; ref = $Matches[1] }
        }
    }
    return [pscustomobject]@{
        TrackerHint = $hint
        Stack = $stack; RootApp = $app; IsNew = $isNew
        HasGit = (& $has '.git'); HasProfile = (& $has '.enesi/progetto.json')
        LaravelVersion = (Get-LaravelVersion $appDir); Boost = $boost
        Candidates = [pscustomobject]$cand; Warnings = [string[]]$warn.ToArray()
    }
}

function Get-ProfileProp($o, [string]$name) {
    $v = $null
    if ($o -is [System.Collections.IDictionary]) { if ($o.Contains($name)) { $v = $o[$name] } }
    elseif ($null -ne $o -and $o.PSObject.Properties[$name]) { $v = $o.PSObject.Properties[$name].Value }
    if ($v -is [array]) { return ,$v }   # keep empty/one-element arrays from unrolling
    return $v
}
function Get-ProfileKeys($o) {
    if ($o -is [System.Collections.IDictionary]) { return @($o.Keys) }
    if ($null -ne $o) { return @($o.PSObject.Properties | ForEach-Object { $_.Name }) }
    return @()
}

# Relative, inside the root: no '..' segment, no absolute/drive/UNC/home path.
function Test-RelativeInside($p) {
    if ($p -isnot [string] -or $p.Length -eq 0) { return $false }
    if ($p -match '^[\\/~]' -or $p -match '^[A-Za-z]:') { return $false }
    return (@($p -split '[\\/]') -cnotcontains '..')
}

function Test-ProfileObject($o) { return ($o -is [System.Collections.IDictionary] -or $o -is [System.Management.Automation.PSCustomObject]) }
function Add-UnknownKeys($o, [string[]]$allowed, [string]$prefix, $pr) {
    foreach ($k in (Get-ProfileKeys $o)) { if ($allowed -cnotcontains $k) { $pr.Add("$prefix$k : unknown key") } }
}

function Test-EnesiProfile($profile) {
    $pr = New-Object System.Collections.Generic.List[string]
    if ($null -eq $profile) { return [string[]]@('profile is empty') }
    if (-not (Test-ProfileObject $profile)) { return [string[]]@('profile must be a JSON object') }
    Add-UnknownKeys $profile @('schema', 'stack', 'root_app', 'plans_dir', 'verify', 'tracker', 'onboarded_with') '' $pr
    if ((Get-ProfileProp $profile 'schema') -ne 1) { $pr.Add('schema must be 1') }
    if (@('master-laravel', 'laravel', 'master-legacy', 'other') -cnotcontains (Get-ProfileProp $profile 'stack')) { $pr.Add('stack must be one of master-laravel, laravel, master-legacy, other') }
    if (-not (Test-RelativeInside (Get-ProfileProp $profile 'root_app'))) { $pr.Add('root_app must be a relative path inside the project root (no .. segments)') }
    if ((Get-ProfileKeys $profile) -ccontains 'plans_dir') {
        $pd = Get-ProfileProp $profile 'plans_dir'
        # matched against git paths: '/' segments of [A-Za-z0-9._-], none '.', '..' or ending in '.'; never under .git or .enesi/tmp
        $ok = (Test-RelativeInside $pd)
        if ($ok) {
            $seg = @($pd.Substring(0, $pd.Length - $(if ($pd.EndsWith('/')) { 1 } else { 0 })) -split '/')
            foreach ($x in $seg) { if ($x -cnotmatch '^[A-Za-z0-9._-]+\z' -or $x.EndsWith('.')) { $ok = $false } }
            if ($seg[0] -ieq '.git' -or ($seg.Count -ge 2 -and $seg[0] -ieq '.enesi' -and $seg[1] -ieq 'tmp')) { $ok = $false }
        }
        if (-not $ok) { $pr.Add('plans_dir must be a relative path inside the project root with / separators: segments of letters, digits, . _ - (no . or .. segment, none ending in .), not under .git or .enesi/tmp') }
    }
    $verify = Get-ProfileProp $profile 'verify'
    if (-not (Test-ProfileObject $verify)) { $pr.Add('verify must be an object'); $verify = $null }
    if ((Get-ProfileProp $profile 'onboarded_with') -isnot [string]) { $pr.Add('onboarded_with must be a string') }
    foreach ($k in (Get-ProfileKeys $verify)) {
        if (@('test', 'format', 'static', 'build', 'audit') -cnotcontains $k) { $pr.Add("verify.$k : unknown check"); continue }
        $e = Get-ProfileProp $verify $k
        if ($null -eq $e) { continue }
        if (Test-ProfileObject $e) { Add-UnknownKeys $e @('cmd', 'cwd', 'required', 'timeout') "verify.$k." $pr }
        $cmd = Get-ProfileProp $e 'cmd'
        $req = Get-ProfileProp $e 'required'
        if ($req -isnot [bool]) { $pr.Add("verify.$k : required must be true or false") }
        if ($null -eq $cmd) { if ($req -eq $true) { $pr.Add("verify.$k : required but has no command") }; continue }
        if ($cmd -isnot [array] -or $cmd.Count -eq 0) { $pr.Add("verify.$k : cmd must be a non-empty array of strings"); continue }
        for ($i = 0; $i -lt $cmd.Count; $i++) {
            $a = $cmd[$i]
            if ($a -isnot [string] -or $a.Length -eq 0) { $pr.Add("verify.$k : cmd[$i] must be a non-empty string"); continue }
            if ($i -eq 0 -and $a -cmatch '^\{(php|composer|node|npm)\}$') { continue }
            if ($a -match '\{[^{}]*\}') { $pr.Add("verify.$k : cmd[$i] has a placeholder token; only {php}, {composer}, {node}, {npm} are allowed, as the first element") }
        }
        if (-not (Test-RelativeInside (Get-ProfileProp $e 'cwd'))) { $pr.Add("verify.$k : cwd must be a relative path inside the project root (no .. segments)") }
        $to = Get-ProfileProp $e 'timeout'
        if ($null -ne $to -and (($to -isnot [int] -and $to -isnot [long]) -or $to -lt 1 -or $to -gt 3600)) { $pr.Add("verify.$k : timeout must be an integer between 1 and 3600 (seconds)") }
    }
    $tr = Get-ProfileProp $profile 'tracker'
    if ($null -ne $tr -and -not (Test-ProfileObject $tr)) { $pr.Add('tracker must be an object or null') }
    elseif ($null -ne $tr) {
        Add-UnknownKeys $tr @('type', 'ref', 'board', 'url', 'states') 'tracker.' $pr
        $type = Get-ProfileProp $tr 'type'
        if (@('jira', 'trello', 'github', 'deck') -cnotcontains $type) { $pr.Add('tracker.type must be one of jira, trello, github, deck') }
        $ref = Get-ProfileProp $tr 'ref'
        if ($ref -isnot [string] -or $ref.Length -eq 0) { $pr.Add('tracker.ref must be a non-empty string') }
        elseif ($type -ceq 'deck' -and -not $ref.StartsWith('https://', [StringComparison]::Ordinal)) { $pr.Add('tracker.ref must be the Nextcloud base URL starting with https:// for deck') }
        $bd = Get-ProfileProp $tr 'board'
        if ($null -ne $bd -and ($bd -isnot [string] -or $bd.Length -eq 0)) { $pr.Add('tracker.board must be a non-empty string') }
        $url = Get-ProfileProp $tr 'url'
        if ($null -ne $url -and $url -isnot [string]) { $pr.Add('tracker.url must be a string') }
        $st = Get-ProfileProp $tr 'states'
        if ($null -ne $st -and -not (Test-ProfileObject $st)) { $pr.Add('tracker.states must be an object') }
        elseif ($null -ne $st) { Add-UnknownKeys $st @('start', 'delivered') 'tracker.states.' $pr }
        foreach ($k in 'start', 'delivered') {
            $sv = Get-ProfileProp $st $k
            if ($null -ne $sv -and $sv -isnot [string]) { $pr.Add("tracker.states.$k must be a string") }
        }
    }
    return [string[]]$pr.ToArray()
}

# Canonical file text: fixed key order, LF line endings, trailing newline. Throws on an invalid profile.
function ConvertTo-EnesiProfileText($profile) {
    $problems = @(Test-EnesiProfile $profile)
    if ($problems.Count -gt 0) { throw ("invalid profile: " + ($problems -join '; ')) }
    $v = [ordered]@{}
    foreach ($k in 'test', 'format', 'static', 'build', 'audit') {
        $e = Get-ProfileProp (Get-ProfileProp $profile 'verify') $k
        if ($null -eq $e) { $v[$k] = $null; continue }
        $c = Get-ProfileProp $e 'cmd'
        if ($null -eq $c) { $v[$k] = $null; continue }
        $v[$k] = [ordered]@{ cmd = [string[]]@($c); cwd = [string](Get-ProfileProp $e 'cwd'); required = [bool](Get-ProfileProp $e 'required') }
        $to = Get-ProfileProp $e 'timeout'; if ($null -ne $to) { $v[$k]['timeout'] = [int]$to }
    }
    $out = [ordered]@{
        schema = 1; stack = [string](Get-ProfileProp $profile 'stack'); root_app = [string](Get-ProfileProp $profile 'root_app')
    }
    $pd = Get-ProfileProp $profile 'plans_dir'; if ($null -ne $pd) { $out['plans_dir'] = [string]$pd }
    $out['verify'] = $v
    $tr = Get-ProfileProp $profile 'tracker'
    if ($null -ne $tr) {
        $t = [ordered]@{ type = [string](Get-ProfileProp $tr 'type'); ref = [string](Get-ProfileProp $tr 'ref') }
        $b = Get-ProfileProp $tr 'board'; if ($null -ne $b) { $t['board'] = [string]$b }
        $u = Get-ProfileProp $tr 'url'; if ($null -ne $u) { $t['url'] = [string]$u }
        $st = Get-ProfileProp $tr 'states'
        if ($null -ne $st) {
            $s2 = [ordered]@{}
            foreach ($k in 'start', 'delivered') { $sv = Get-ProfileProp $st $k; if ($null -ne $sv) { $s2[$k] = [string]$sv } }
            $t['states'] = $s2
        }
        $out['tracker'] = $t
    }
    $out['onboarded_with'] = [string](Get-ProfileProp $profile 'onboarded_with')
    return (((ConvertTo-Json -InputObject $out -Depth 8) -replace "`r`n", "`n") + "`n")
}

# Folder of the saved plans, relative with '/', no trailing '/': the profile's plans_dir or docs/piani.
function Get-PlansDir($profile) {
    $pd = Get-ProfileProp $profile 'plans_dir'
    if ($pd -is [string] -and $pd.TrimEnd('/')) { return $pd.TrimEnd('/') }
    return 'docs/piani'
}
# Each prefix of a relative path: 'a/b/c' -> a, a/b, a/b/c.
function Get-PathPrefixes([string]$rel) {
    $x = ''; foreach ($part in ($rel -split '/')) { if ($x) { $x += '/' }; $x += $part; $x }
}

function Write-EnesiProfile([string]$root, $profile) {
    $text = ConvertTo-EnesiProfileText $profile
    $dir = Join-Path $root '.enesi'
    $path = Join-Path $dir 'progetto.json'
    # Same content already on disk (maybe with CRLF from git): leave its bytes alone.
    $old = $null; try { $old = ConvertTo-EnesiProfileText (Read-JsonFile $path (New-Object System.Collections.Generic.List[string])) } catch { }
    if ($old -ceq $text) { return $path }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false))
    return $path
}

function Get-BytesHash([byte[]]$bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    # CR bytes dropped: a CRLF checkout (git autocrlf) keeps the approval
    $b = [byte[]]@($bytes | Where-Object { $_ -ne 13 })
    try { return (($sha.ComputeHash($b) | ForEach-Object { $_.ToString('x2') }) -join '') }
    finally { $sha.Dispose() }
}
function Get-ProfileHash([string]$root) {
    $p = Join-Path $root '.enesi/progetto.json'
    if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { return $null }
    return (Get-BytesHash ([IO.File]::ReadAllBytes($p)))
}

function Get-RootKey([string]$root) {
    $k = [IO.Path]::GetFullPath($root)
    if ($k.Length -gt 1) { $k = $k.TrimEnd('\', '/') }
    return $k
}

# Properties of a JSON file's object whose key is a root path; empty on missing or corrupt file.
function Read-LocalObject([string]$path) {
    try {
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
        if ([IO.File]::ReadAllText($path).Trim().Length -eq 0) { return [pscustomobject]@{} }   # 0-byte file after an interrupted write
        # ReadAllText decodes UTF-8 by default; Get-Content in 5.1 would read BOM-less UTF-8 as ANSI and garble non-ASCII paths.
        $o = [IO.File]::ReadAllText($path).TrimStart([char]0xFEFF) | ConvertFrom-Json -ErrorAction Stop
        if ($o -is [pscustomobject]) { return $o }
    } catch { }
    return $null
}

function Find-RootValue($obj, [string]$root) {
    if ($null -eq $obj) { return $null }
    $key = Get-RootKey $root
    $cmp = if ((Get-CurrentOs) -eq 'windows') { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
    foreach ($p in $obj.PSObject.Properties) {
        try { if ([string]::Equals((Get-RootKey $p.Name), $key, $cmp)) { return $p.Value } } catch { }
    }
    return $null
}

function Save-ProfileApproval([string]$root, [string]$claudeHome) {
    $hash = Get-ProfileHash $root
    if ($null -eq $hash) { throw "no profile in $root" }
    $dir = Join-Path $claudeHome 'enesi-method'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $path = Join-Path $dir 'approvati.json'
    $key = Get-RootKey $root
    $cmp = if ((Get-CurrentOs) -eq 'windows') { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
    $map = [ordered]@{}
    $old = Read-LocalObject $path
    if ($null -eq $old -and (Test-Path -LiteralPath $path -PathType Leaf)) { Copy-Item -LiteralPath $path -Destination ($path + '.bak') -Force }
    if ($null -ne $old) {
        foreach ($p in $old.PSObject.Properties) {
            if (-not [string]::Equals((Get-RootKey $p.Name), $key, $cmp)) { $map[$p.Name] = [string]$p.Value }
        }
    }
    $map[$key] = $hash
    [IO.File]::WriteAllText($path, ((ConvertTo-Json -InputObject $map) + "`n"), (New-Object Text.UTF8Encoding $false))
}

# $hash: hash of bytes the caller already read (avoids a second read of the file); default reads the file.
function Test-ProfileApproved([string]$root, [string]$claudeHome, [string]$hash = '') {
    try {
        if (-not $hash) { $hash = Get-ProfileHash $root }
        if ($null -eq $hash) { return $false }
        $v = Find-RootValue (Read-LocalObject (Join-Path $claudeHome 'enesi-method/approvati.json')) $root
        return ($v -is [string] -and $v -ceq $hash)
    } catch { return $false }
}

function Resolve-ToolPath([string]$tool, [string]$root, [string]$claudeHome) {
    try {
        $o = Read-LocalObject (Join-Path $claudeHome 'enesi-method/locale.json')
        if ($null -ne $o) {
            $proj = Find-RootValue (Get-ProfileProp $o 'projects') $root
            $v = Get-ProfileProp $proj $tool
            if ($v -is [string] -and $v) { return $v }
            $v = Get-ProfileProp (Get-ProfileProp $o 'tools') $tool
            if ($v -is [string] -and $v) { return $v }
        }
    } catch { }
    return $tool
}

# Per-developer secrets in secrets.json (never locale.json, which Claude reads), projects["<root>"].<name>; never in the repository.
function Get-LocalFileObject([string]$path) {
    $o = Read-LocalObject $path
    if ($null -eq $o) {
        if (Test-Path -LiteralPath $path -PathType Leaf) { throw "cannot read $path : fix it first" }   # never drop existing data
        $o = [pscustomobject]@{}
    }
    return $o
}
function Get-ProjectsObject($o, [string]$path) {
    $projects = Get-ProfileProp $o 'projects'
    if ($null -eq $projects) { $projects = [pscustomobject]@{}; $o | Add-Member -NotePropertyName projects -NotePropertyValue $projects -Force }
    elseif ($projects -isnot [System.Management.Automation.PSCustomObject]) { throw "$path : projects is not an object" }
    return $projects
}
function Write-LocalJson([string]$path, $o) {
    [IO.File]::WriteAllText($path, ((ConvertTo-Json -InputObject $o -Depth 8) + "`n"), (New-Object Text.UTF8Encoding $false))
}
function Save-LocalSecret([string]$root, [string]$claudeHome, [string]$name, $value) {
    $dir = Join-Path $claudeHome 'enesi-method'
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $path = Join-Path $dir 'secrets.json'
    $locPath = Join-Path $dir 'locale.json'
    $o = Get-LocalFileObject $path
    $projects = Get-ProjectsObject $o $path
    $loc = $null; $moved = $false
    if (Test-Path -LiteralPath $locPath -PathType Leaf) {   # legacy: a deck entry in locale.json moves here
        $loc = Get-LocalFileObject $locPath
        $lp = Get-ProfileProp $loc 'projects'
        if ($lp -is [System.Management.Automation.PSCustomObject]) {
            foreach ($p in @($lp.PSObject.Properties)) {
                if ($p.Value -is [System.Management.Automation.PSCustomObject] -and $p.Value.PSObject.Properties['deck']) {
                    if ($null -eq (Find-RootValue $projects $p.Name)) { $projects | Add-Member -NotePropertyName (Get-RootKey $p.Name) -NotePropertyValue ([pscustomobject]@{ deck = $p.Value.deck }) -Force }
                    $p.Value.PSObject.Properties.Remove('deck'); $moved = $true
                }
            }
        }
    }
    $proj = Find-RootValue $projects $root
    if ($null -eq $proj) { $proj = [pscustomobject]@{}; $projects | Add-Member -NotePropertyName (Get-RootKey $root) -NotePropertyValue $proj -Force }
    elseif ($proj -isnot [System.Management.Automation.PSCustomObject]) { throw "$path : the entry for this root is not an object" }
    $proj | Add-Member -NotePropertyName $name -NotePropertyValue $value -Force
    if ((Get-CurrentOs) -ne 'windows') {   # mode 600 before the secret is written
        if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { [IO.File]::WriteAllText($path, '') }
        $r = Invoke-External 'chmod' @('600', $path) '' 10
        if ($r.ExitCode -ne 0) { throw "cannot set mode 600 on $path" }
    }
    Write-LocalJson $path $o
    if ($moved) { Write-LocalJson $locPath $loc }   # only after secrets.json is safely written
}

function Get-LocalSecret([string]$root, [string]$claudeHome, [string]$name) {
    try { return (Get-ProfileProp (Find-RootValue (Get-ProfileProp (Read-LocalObject (Join-Path $claudeHome 'enesi-method/secrets.json')) 'projects') $root) $name) }
    catch { return $null }
}

# --- Delivery (/enesi-method:consegna, step 1): read-only git state, only `git fetch` writes ---

# Why a changed file gets no .diff ('' = it gets one).
function Get-DeliverySkipReason([string]$path) {
    $leaf = ($path -split '/')[-1]
    if (@('composer.lock', 'package-lock.json', 'yarn.lock', 'pnpm-lock.yaml') -ccontains $leaf) { return 'lock file' }
    if ("/$path" -cmatch '/(vendor|node_modules)/' -or "/$path" -cmatch '/public/build/') { return 'excluded folder' }
    return ''
}

# Ticket keys named in commit Subject/Body, per tracker type: distinct, in order of appearance. Text is untrusted: regex only,
# config values escaped. GitHub keys are '#N'; Deck ref is the Nextcloud base URL; Trello gives the card id.
function Get-TicketKeys($tracker, [object[]]$commits) {
    $type = [string](Get-ProfileProp $tracker 'type'); $ref = [string](Get-ProfileProp $tracker 'ref')
    $e = [regex]::Escape($ref.TrimEnd('/'))
    $pat = switch ($type) {
        'jira'   { "\b($e-\d+)\b" }
        'github' { "(?<![\w/.&-])(?i:$e)#(\d+)(?!\w)|(?<![\w/&])#(\d+)(?!\w)" }
        'trello' { '(?<![\w.-])(?i:trello\.com)/c/([A-Za-z0-9]+)' }
        'deck'   { "(?i:$e)(?:/index\.php)?/apps/deck/(?:#/)?(?:board/\d+/)?card/(\d+)" }
        default  { $null }
    }
    $keys = New-Object System.Collections.Generic.List[string]
    if (-not $pat -or -not $ref) { return [string[]]@() }
    foreach ($c in @($commits)) {
        foreach ($text in @([string]$c.Subject, [string]$c.Body)) {
            foreach ($m in [regex]::Matches($text, $pat)) {
                $k = if ($type -ceq 'github') { '#' + $(if ($m.Groups[1].Success) { $m.Groups[1].Value } else { $m.Groups[2].Value }) }
                     else { $m.Groups[1].Value }
                if (-not $keys.Contains($k)) { $keys.Add($k) }
            }
        }
    }
    return [string[]]$keys.ToArray()   # unrolls in the pipeline: callers always wrap in [string[]]@(...)
}

# Plans of the delivery (relative paths with '/', at most 3, newest name first): <plansDir>/*.md (Get-PlansDir) among the delivered files that still
# exist as regular files, plus, when the commits name tickets, plans whose first 'Ticket:' line names one of them. Read from disk (clean tree = HEAD).
# First 'Ticket:' line within the first 20 lines of a plan, or $null (head only: a plan is untrusted and can be large).
function Read-PlanTicketLine([string]$path) {
    $line = $null; $sr = New-Object IO.StreamReader($path, [Text.Encoding]::UTF8)
    try { for ($n = 0; $n -lt 20 -and $null -eq $line; $n++) { $l = $sr.ReadLine(); if ($null -eq $l) { break }; if ($l.StartsWith('Ticket:', [StringComparison]::Ordinal)) { $line = $l } } }
    finally { $sr.Dispose() }
    return $line
}

# Read-only state for /enesi-method:progetta. Links (relative paths among .enesi, .enesi/tmp, .enesi/tmp/.gitignore,
# .enesi/tmp/egm and each segment of PlansDir) are reported and never followed. ClaudeMdLine = value of 'EGM artifact directory:'
# in the root CLAUDE.md (''), GitIgnoreOk = .enesi/tmp/.gitignore is exactly '*', EgmFiles = names in .enesi/tmp/egm,
# RootEgmFiles = known EGM drafts left in the root, Plans = <PlansDir>/*.md newest first with the Ticket value ('' if none),
# PlansDir = Get-PlansDir of the valid profile (else docs/piani), ProfileValid = the profile exists and is valid, HtaccessOk = .enesi/.htaccess is a regular file with 'Require all denied'.
function Get-DesignState([string]$root, [string]$claudeHome) {
    $pw = New-Object System.Collections.Generic.List[string]; $prof = $null
    $pp = Join-Path $root '.enesi/progetto.json'
    if (-not (Test-IsLink (Join-Path $root '.enesi')) -and -not (Test-IsLink $pp)) { $prof = Read-JsonFile $pp $pw }
    if ($pw.Count -gt 0 -or @(Test-EnesiProfile $prof).Count -gt 0) { $prof = $null }
    $pvalid = ($null -ne $prof)
    $pdir = Get-PlansDir $prof
    $rel = @('.enesi', '.enesi/tmp', '.enesi/tmp/.gitignore', '.enesi/tmp/egm', '.enesi/tmp/egm/piano_bozza.md') + @(Get-PathPrefixes $pdir)
    $links = [string[]]@($rel | Select-Object -Unique | Where-Object { Test-IsLink (Join-Path $root $_) })
    $safe = { param([string]$r) $x = ''; foreach ($part in ($r -split '/')) { if ($x) { $x += '/' }; $x += $part; if ($links -ccontains $x) { return $false } }; $true }
    $file = { param([string]$r) $p = Join-Path $root $r; (& $safe $r) -and (Test-Path -LiteralPath $p -PathType Leaf) -and -not (Test-IsLink $p) }

    $line = ''
    if ((Test-Path -LiteralPath (Join-Path $root 'CLAUDE.md') -PathType Leaf) -and -not (Test-IsLink (Join-Path $root 'CLAUDE.md'))) {
        foreach ($l in ([IO.File]::ReadAllText((Join-Path $root 'CLAUDE.md')) -split "`r?`n")) {
            if ($l.StartsWith('EGM artifact directory:', [StringComparison]::Ordinal)) { $line = $l.Substring(23).Trim(); break }
        }
    }
    $gi = (& $file '.enesi/tmp/.gitignore') -and ([IO.File]::ReadAllText((Join-Path $root '.enesi/tmp/.gitignore')).Trim() -ceq '*')
    $egm = @(); $ed = Join-Path $root '.enesi/tmp/egm'
    if ((& $safe '.enesi/tmp/egm') -and (Test-Path -LiteralPath $ed -PathType Container)) { $egm = @(Get-ChildItem -LiteralPath $ed -Force | ForEach-Object { $_.Name } | Sort-Object) }
    $known = @('egm_lite_checklist.md', 'egm_lite_alternatives.md', 'concepts_brief.md', 'design_draft.md', 'discussion_summary.md')
    $rootEgm = @(Get-ChildItem -LiteralPath $root -File -Force | Where-Object { $known -ccontains $_.Name -or $_.Name -cmatch '^[a-z_]+_report\.md$' } | ForEach-Object { $_.Name } | Sort-Object)
    $ht = (& $file '.enesi/.htaccess') -and ([IO.File]::ReadAllText((Join-Path $root '.enesi/.htaccess')) -match '(?m)^\s*Require\s+all\s+denied\b')
    $plans = @()
    if ((& $safe $pdir) -and (Test-Path -LiteralPath (Join-Path $root $pdir) -PathType Container)) {
        $names = @(Get-ChildItem -LiteralPath (Join-Path $root $pdir) -Filter '*.md' -File -Force | ForEach-Object { $_.Name })
        $arr = [string[]]$names; [Array]::Sort($arr, [StringComparer]::Ordinal); [Array]::Reverse($arr)
        foreach ($n in $arr) {
            $r = $pdir + '/' + $n; if (-not (& $file $r)) { continue }
            $t = Read-PlanTicketLine (Join-Path $root $r); $v = ''; if ($t) { $v = $t.Substring(7).Trim() }
            $plans += [pscustomobject]@{ Path = $r; Ticket = $v }
        }
    }
    [pscustomobject]@{
        Links = $links; ClaudeMdLine = $line; GitIgnoreOk = [bool]$gi; EgmFiles = [string[]]$egm; RootEgmFiles = [string[]]$rootEgm
        Plans = [object[]]$plans; PlansDir = $pdir; ProfileValid = [bool]$pvalid; HtaccessOk = [bool]$ht; ProfileApproved = [bool](Test-ProfileApproved $root $claudeHome)
    }
}

function Get-DeliveryPlans([string]$root, [string[]]$files, [string[]]$tickets, $tracker, [string]$plansDir = 'docs/piani') {
    $dir = Join-Path $root $plansDir
    $found = New-Object System.Collections.Generic.List[string]
    if (-not (Test-Path -LiteralPath $dir -PathType Container) -or @(Get-PathPrefixes $plansDir | Where-Object { Test-IsLink (Join-Path $root $_) }).Count -gt 0) { return [string[]]@() }
    $regular = { param($rel) $f = Join-Path $root $rel; (Test-Path -LiteralPath $f -PathType Leaf) -and -not (Test-IsLink $f) }
    $pat = '^' + [regex]::Escape($plansDir) + '/[^/]+\.md$'
    foreach ($f in @($files)) { if ($f -cmatch $pat -and (& $regular $f) -and -not $found.Contains($f)) { $found.Add($f) } }
    if (@($tickets).Count -gt 0) {
        foreach ($it in @(Get-ChildItem -LiteralPath $dir -Filter '*.md' -File -Force)) {
            $rel = $plansDir + '/' + $it.Name
            if ($found.Contains($rel) -or -not (& $regular $rel)) { continue }
            $line = Read-PlanTicketLine $it.FullName
            if (-not $line) { continue }
            $keys = [string[]]@(Get-TicketKeys $tracker @([pscustomobject]@{ Subject = [string]$line; Body = '' }))
            if (@($keys | Where-Object { @($tickets) -ccontains $_ }).Count -gt 0) { $found.Add($rel) }
        }
    }
    $arr = $found.ToArray(); [Array]::Sort($arr, [StringComparer]::Ordinal); [Array]::Reverse($arr)
    return [string[]]@($arr | Select-Object -First 3)
}

# Returns Ok, Problems, Warnings, Tickets (see Get-TicketKeys), Plans (see Get-DeliveryPlans; empty on early returns), Commits (Id, Author, Subject, Body), Files (all changed paths, plain),
# Skipped (Path, Reason: files listed in Files but without a .diff), Diffs (Path, File: name inside DiffDir),
# DiffDir (<root>/.enesi/tmp/enesi-consegna-*, ignored by git) and Base (sha the diffs start from). Any unexpected git failure throws.
function Get-DeliveryState([string]$root, [scriptblock]$runner, [string]$outDir, [string]$base = '', [string]$claudeHome = '') {
    if (-not $runner) { $runner = { param($f, $a, $w, $t, $v) Invoke-External $f $a $w $t $v } }
    if (-not $claudeHome) { $claudeHome = Get-ClaudeHome }
    $problems = New-Object System.Collections.Generic.List[string]
    $warnings = New-Object System.Collections.Generic.List[string]
    $tickets = [string[]]@(); $plans = [string[]]@(); $commits = @(); $files = @(); $skipped = @(); $diffs = @(); $diffDir = ''; $baseSha = ''
    $done = {
        [pscustomobject]@{ Ok = ($problems.Count -eq 0); Problems = [string[]]$problems.ToArray(); Warnings = [string[]]$warnings.ToArray()
            Tickets = [string[]]@($tickets); Plans = [string[]]@($plans); Commits = [object[]]@($commits); Files = [string[]]@($files); Skipped = [object[]]@($skipped); Diffs = [object[]]@($diffs); DiffDir = $diffDir; Base = $baseSha }
    }
    $git = { param([string[]]$a, [int]$t = 60, [hashtable]$v = $null) & $runner 'git' (@('--no-optional-locks', '-c', 'core.quotepath=off') + $a) $root $t $v }
    $firstErr = { param($r) ((([string]$r.Stderr) -split "`r?`n" | Where-Object { $_ } | Select-Object -First 1) -replace '[^\x20-\x7E]', '?') }
    # A failed or timed-out call never counts as empty output.
    $must = { param($r, [string]$what) if (-not $r.Found -or $r.TimedOut -or $r.ExitCode -ne 0) { throw "git $what failed: $($r.Stderr)" }; $r }
    $lines = { param($r) @(([string]$r.Stdout) -split "`r?`n" | Where-Object { $_ }) }

    $pw = New-Object System.Collections.Generic.List[string]
    $prof = Read-JsonFile (Join-Path $root '.enesi/progetto.json') $pw
    if ($null -eq $prof -or $pw.Count -gt 0 -or @(Test-EnesiProfile $prof).Count -gt 0) { $problems.Add('profile missing or invalid'); return (& $done) }
    if (-not (Test-ProfileApproved $root $claudeHome)) { $problems.Add('profile not approved on this machine'); return (& $done) }

    # --show-cdup is empty exactly at the top level (and symlink-safe, unlike comparing --show-toplevel).
    $r = & $git @('rev-parse', '--show-cdup') 60 @{ LC_ALL = 'C' }   # untranslated message to match below
    if (-not $r.Found) { $problems.Add('git not found'); return (& $done) }
    if ($r.TimedOut) { throw 'git rev-parse timed out' }
    if ($r.ExitCode -ne 0 -and [string]$r.Stderr -notmatch 'not a git repository') { throw "git rev-parse failed: $(& $firstErr $r)" }   # e.g. dubious ownership
    if ($r.ExitCode -ne 0 -or ([string]$r.Stdout).Trim()) { $problems.Add('not a git repository root'); return (& $done) }
    $gd = ([string](& $must (& $git @('rev-parse', '--absolute-git-dir')) 'rev-parse').Stdout).Trim()
    $r = & $git @('symbolic-ref', '-q', 'HEAD')
    if (-not $r.Found -or $r.TimedOut -or ($r.ExitCode -ne 0 -and $r.ExitCode -ne 1)) { throw "git symbolic-ref failed: $(& $firstErr $r)" }
    if ($r.ExitCode -eq 1) { $problems.Add('detached HEAD') }
    if (@('rebase-merge', 'rebase-apply', 'MERGE_HEAD', 'CHERRY_PICK_HEAD') | Where-Object { Test-Path -LiteralPath (Join-Path $gd $_) }) { $problems.Add('rebase or merge in progress') }
    if (([string](& $must (& $git @('status', '--porcelain') 180) 'status').Stdout).Trim()) { $problems.Add('working tree not clean') }
    if ($problems.Count -gt 0) { return (& $done) }

    if ((& $lines (& $must (& $git @('remote')) 'remote')).Count -gt 0) {
        $fenv = @{ GIT_TERMINAL_PROMPT = '0' }
        # BatchMode only when the developer has no ssh setup of their own (it would override core.sshCommand/GIT_SSH).
        if (-not $env:GIT_SSH_COMMAND -and -not $env:GIT_SSH -and (& $git @('config', '--get', 'core.sshCommand')).ExitCode -eq 1) { $fenv['GIT_SSH_COMMAND'] = 'ssh -o BatchMode=yes' }
        $f = & $git @('-c', 'credential.interactive=never', 'fetch', '--no-recurse-submodules') 120 $fenv
        if ($f.TimedOut -or $f.ExitCode -ne 0) { $warnings.Add('git fetch failed: working with local state') }
    }
    # rev-list HEAD --not --remotes returns the whole history when no remote ref exists: detect that first.
    $remoteRefs = @(& $lines (& $must (& $git @('for-each-ref', '--format=%(refname)', 'refs/remotes')) 'for-each-ref'))
    if (-not $base -and $remoteRefs.Count -eq 0) { $problems.Add('no remote: base required'); return (& $done) }
    $r = & $git @('rev-parse', '--verify', '-q', 'HEAD')
    if (-not $r.Found -or $r.TimedOut -or ($r.ExitCode -ne 0 -and $r.ExitCode -ne 1)) { throw "git rev-parse HEAD failed: $(& $firstErr $r)" }
    if ($r.ExitCode -eq 1) { $problems.Add('nothing to deliver'); return (& $done) }   # unborn branch

    if ($base) {   # resolved to a commit sha: later calls never see user text
        if ($base.StartsWith('-')) { throw "invalid base: $base" }
        $r = & $git @('rev-parse', '--verify', '--end-of-options', "$base^{commit}")
        if (-not $r.Found -or $r.TimedOut -or $r.ExitCode -ne 0) { throw "invalid base: $base" }
        $base = ([string]$r.Stdout).Trim()
    }
    $exclude = @('--not'); if ($base) { $exclude += $base } else { $exclude += '--remotes' }
    $r = & $must (& $git (@('log', '--no-merges', '--no-show-signature', '-z', '--format=%H%x1f%an%x1f%s%x1f%b', 'HEAD') + $exclude)) 'log'
    $commits = @(([string]$r.Stdout -split "`0") | Where-Object { $_.Trim() } | ForEach-Object {
        $f = $_.TrimStart("`r", "`n") -split [char]0x1F, 4
        [pscustomobject]@{ Id = $f[0]; Author = $f[1]; Subject = $f[2]; Body = ([string]$f[3]).TrimEnd() }
    })
    if ($commits.Count -eq 0) { $problems.Add('nothing to deliver'); return (& $done) }
    $tickets = [string[]]@(Get-TicketKeys (Get-ProfileProp $prof 'tracker') $commits)

    # Diff base: with -Base, merge-base(HEAD, base). Otherwise the boundary commits of HEAD --not --remotes (the pushed
    # commits the new work sits on); with several (e.g. a merged pushed main) the one with fewest commits up to HEAD.
    $cands = @()
    if ($base) {
        $m = & $git @('merge-base', 'HEAD', $base)
        if ($m.TimedOut -or -not $m.Found -or $m.ExitCode -gt 1) { throw "git merge-base failed: $($m.Stderr)" }
        if ($m.ExitCode -eq 0) { $cands = @(([string]$m.Stdout).Trim()) }
    } else {
        $cands = @(& $lines (& $must (& $git @('rev-list', '--boundary', 'HEAD', '--not', '--remotes')) 'rev-list') | Where-Object { $_.StartsWith('-') } | ForEach-Object { $_.Substring(1) })
    }
    $best = $null; $bestN = [int]::MaxValue
    foreach ($sha in $cands) {
        if ($cands.Count -eq 1) { $best = $sha; break }
        $n = [int](([string](& $must (& $git @('rev-list', '--count', "$sha..HEAD")) 'rev-list --count').Stdout).Trim())
        if ($n -lt $bestN) { $best = $sha; $bestN = $n }
    }
    if (-not $best) {
        $best = '4b825dc642cb6eb9a060e54bf8d69288fbd09020'   # empty tree
        $warnings.Add('no common base with remotes: diff against empty tree')
    }
    $baseSha = $best

    $dflags = @('--no-color', '--no-ext-diff', '--no-textconv', '--no-renames')
    $r = & $must (& $git (@('diff', '-z', '--numstat') + $dflags + @($baseSha, 'HEAD'))) 'diff'
    if (-not $outDir) {   # tests may pass their own directory; the default lives in the project, where the reviewer may read
        $tmp = Join-Path (Join-Path $root '.enesi') 'tmp'; $gi = Join-Path $tmp '.gitignore'
        foreach ($p in @((Split-Path -Parent $tmp), $tmp, $gi)) { if (Test-IsLink $p) { throw "delivery dir refused: $p is a link" } }
        New-Item -ItemType Directory -Force -Path $tmp | Out-Null
        [IO.File]::WriteAllText($gi, "*`n", (New-Object Text.UTF8Encoding $false))   # ignores the folder and itself: git status stays clean
        $outDir = Join-Path $tmp ('enesi-consegna-' + [guid]::NewGuid().ToString('N'))
    }
    $created = -not (Test-Path -LiteralPath $outDir)
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null
    if (Test-IsLink $outDir) { throw "delivery dir refused: $outDir is a link" }
    $diffDir = $outDir
    try {
        $fl = New-Object System.Collections.Generic.List[string]; $sk = New-Object System.Collections.Generic.List[object]; $df = New-Object System.Collections.Generic.List[object]
        foreach ($rec in (([string]$r.Stdout -split "`0") | Where-Object { $_ })) {
            $p = $rec -split "`t", 3
            if ($p.Count -lt 3) { continue }
            $path = $p[2]; $fl.Add($path)
            $reason = Get-DeliverySkipReason $path
            if (-not $reason -and $p[0] -ceq '-') { $reason = 'binary' }
            if (-not $reason -and ([int]$p[0] + [int]$p[1]) -gt 2000) { $reason = "diff too large: $([int]$p[0] + [int]$p[1]) lines" }
            if (-not $reason -and $df.Count -ge 300) { $reason = 'too many files' }
            if ($reason) { $sk.Add([pscustomobject]@{ Path = $path; Reason = $reason }); continue }
            $d = & $must (& $git (@('diff') + $dflags + @($baseSha, 'HEAD', '--', ":(literal)$path"))) 'diff of a file'
            if (([string]$d.Stdout).Length -gt 524288) { $sk.Add([pscustomobject]@{ Path = $path; Reason = 'diff too large' }); continue }
            $leaf = (($path -split '/')[-1] -replace '[^A-Za-z0-9._-]', '_'); if ($leaf.Length -gt 60) { $leaf = $leaf.Substring(0, 60) }
            $name = ('{0:0000}-{1}.diff' -f ($df.Count + 1), $leaf)   # counter makes it unique; no separators possible
            [IO.File]::WriteAllText((Join-Path $outDir $name), [string]$d.Stdout, (New-Object Text.UTF8Encoding $false))
            $df.Add([pscustomobject]@{ Path = $path; File = $name })
        }
        $files = $fl.ToArray(); $skipped = $sk.ToArray(); $diffs = $df.ToArray()
        if ($files.Count -eq 0) { $warnings.Add('no net changes') }
        $plans = [string[]]@(Get-DeliveryPlans $root ([string[]]@($files)) $tickets (Get-ProfileProp $prof 'tracker') (Get-PlansDir $prof))
        if ($plans.Count -eq 0) { $warnings.Add('no plan found') }
    } catch {
        if ($created) { Remove-Item -LiteralPath $outDir -Recurse -Force -ErrorAction SilentlyContinue }
        throw
    }
    return (& $done)
}

# Files for the reviewer, written into DiffDir (UTF-8 no BOM): commits.txt, files.txt, skipped.txt, mappa.txt (path TAB diff file), plus references/ (copy of the plugin's reviewer attachments).
# Returns the written names. Commit text is untrusted data; author names are left out on purpose.
function Write-DeliveryFiles($st) {
    $enc = New-Object Text.UTF8Encoding $false
    $nl = "`n"; $none = "(nessuno)$nl"
    $c = (@($st.Commits) | ForEach-Object { $t = "$($_.Id.Substring(0, [Math]::Min(10, $_.Id.Length))) $($_.Subject)"; if ($_.Body) { $t += $nl + (($_.Body -split "`r?`n" | ForEach-Object { '    ' + $_ }) -join $nl) }; $t }) -join $nl
    $sk = (@($st.Skipped) | ForEach-Object { "$($_.Path)`t$($_.Reason)" }) -join $nl
    $mp = (@($st.Diffs) | ForEach-Object { "$($_.Path)`t$($_.File)" }) -join $nl
    $fl = (@($st.Files) -join $nl)
    $out = [ordered]@{
        'commits.txt' = $(if ($c) { $c + $nl } else { $none }); 'files.txt' = $(if ($fl) { $fl + $nl } else { $none })
        'skipped.txt' = $(if ($sk) { $sk + $nl } else { $none }); 'mappa.txt' = $(if ($mp) { $mp + $nl } else { $none })
    }
    foreach ($k in $out.Keys) { [IO.File]::WriteAllText((Join-Path $st.DiffDir $k), [string]$out[$k], $enc) }
    # The reviewer's attachments, copied inside the project: reading the plugin folder would ask for permission.
    $refs = Join-Path $st.DiffDir 'references'; New-Item -ItemType Directory -Force -Path $refs | Out-Null
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path (Split-Path -Parent $script:LibDir) 'references') -Filter '*.md' -File)) { Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $refs $f.Name) }
    return [string[]]@(@($out.Keys) + 'references')
}

# Compact state for stdout: counts, commit subjects (no bodies, no authors), no Files list.
function Get-DeliveryCompact($st, [string[]]$written) {
    [pscustomobject]@{
        Ok = $st.Ok; Problems = [string[]]@($st.Problems); Warnings = [string[]]@($st.Warnings); Tickets = [string[]]@($st.Tickets); Plans = [string[]]@($st.Plans)
        DiffDir = $st.DiffDir; Base = $st.Base
        Counts = [pscustomobject]@{ Commits = @($st.Commits).Count; Files = @($st.Files).Count; Skipped = @($st.Skipped).Count; Diffs = @($st.Diffs).Count }
        Subjects = [string[]]@(@($st.Commits) | ForEach-Object { $_.Subject })
        Written = [string[]]@($written)
    }
}

# True when the path is a symbolic link or junction (a committed link could redirect writes outside the project).
function Test-IsLink([string]$p) {
    $it = Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
    return [bool]($null -ne $it -and ($it.LinkType -or ($it.Attributes -band [IO.FileAttributes]::ReparsePoint)))
}
# A delivery directory: leaf enesi-consegna-*, parent = <root>/.enesi/tmp, no link on .enesi, .enesi/tmp or the dir. Returns the full path, or throws.
function Assert-DeliveryDir([string]$dir, [string]$root) {
    if (-not $dir -or -not $root) { throw 'cleanup refused: no directory' }
    $full = [IO.Path]::GetFullPath($dir).TrimEnd('\', '/')
    $tmp = [IO.Path]::GetFullPath((Join-Path (Join-Path $root '.enesi') 'tmp')).TrimEnd('\', '/')
    $parent = [IO.Path]::GetDirectoryName($full); if ($null -eq $parent) { throw 'cleanup refused: not a delivery directory' }
    $parent = $parent.TrimEnd('\', '/')
    $cmp = if ((Get-CurrentOs) -eq 'windows') { [StringComparison]::OrdinalIgnoreCase } else { [StringComparison]::Ordinal }
    if ([IO.Path]::GetFileName($full) -notlike 'enesi-consegna-*' -or -not $parent.Equals($tmp, $cmp)) { throw 'cleanup refused: not a delivery directory' }
    foreach ($p in @((Split-Path -Parent $tmp), $tmp, $full)) { if (Test-IsLink $p) { throw 'cleanup refused: link in the delivery path' } }
    return $full
}
function Remove-DeliveryDir([string]$dir, [string]$root) {
    $full = Assert-DeliveryDir $dir $root
    if (-not (Test-Path -LiteralPath $full -PathType Container)) { return $true }
    Remove-Item -LiteralPath $full -Recurse -Force
    return $true
}
# Every enesi-consegna-* directly under <root>/.enesi/tmp, each with the checks of Remove-DeliveryDir. Returns how many.
function Remove-AllDeliveryDirs([string]$root) {
    if (-not $root) { throw 'cleanup refused: no directory' }
    $tmp = Join-Path (Join-Path $root '.enesi') 'tmp'
    if (-not (Test-Path -LiteralPath $tmp -PathType Container)) { return 0 }
    $n = 0
    foreach ($d in @(Get-ChildItem -LiteralPath $tmp -Force | Where-Object { $_.PSIsContainer -and $_.Name -like 'enesi-consegna-*' })) { $null = Remove-DeliveryDir $d.FullName $root; $n++ }
    return $n
}

# Nextcloud Deck, from the approved profile tracker and the developer's own secrets.json (never printed).
# -CommentFile: posts its text (UTF-8, cut at 1000 chars). -ToStack: moves the card to the stack named like states.start or states.delivered.
# $http = { param($method, $uri, $headers, [byte[]]$body) } returns the parsed JSON (tests inject a fake). Returns a one-line result; throws without headers or credentials.
function Invoke-DeckAction([string]$root, [string]$claudeHome, [string]$card, [string]$commentFile, [string]$toStack, [scriptblock]$http) {
    if ($card -notmatch '^\d{1,12}\z') { throw 'invalid card id' }
    if ((-not $commentFile) -eq (-not $toStack)) { throw 'give exactly one of -CommentFile or -ToStack' }
    $pw = New-Object System.Collections.Generic.List[string]
    $prof = Read-JsonFile (Join-Path $root '.enesi/progetto.json') $pw
    if ($null -eq $prof -or $pw.Count -gt 0 -or @(Test-EnesiProfile $prof).Count -gt 0) { throw 'profile missing or invalid' }
    if (-not (Test-ProfileApproved $root $claudeHome)) { throw 'profile not approved on this machine' }
    $tr = Get-ProfileProp $prof 'tracker'
    if ([string](Get-ProfileProp $tr 'type') -ne 'deck') { throw 'the profile tracker is not deck' }
    $ref = ([string](Get-ProfileProp $tr 'ref')).TrimEnd('/')
    if ($ref -notmatch '^https://[^\s\x00-\x1f\x7f/]+(/[^\s\x00-\x1f\x7f]*)?\z') { throw 'tracker ref is not an https URL' }
    $secret = Get-LocalSecret $root $claudeHome 'deck'
    if (-not $secret -or -not $secret.user -or -not $secret.app_password) { throw "secret not found for ${root}: run -Mode Secret from the project root" }
    if (-not $http) {
        $http = {
            param($method, $uri, $headers, [byte[]]$body)
            [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            $a = @{ Method = $method; Uri = $uri; Headers = $headers; UseBasicParsing = $true; MaximumRedirection = 0; ErrorAction = 'Stop' }   # a 3xx is an error: never follow it with the credentials
            if ($null -ne $body) { $a.Body = $body; $a.ContentType = 'application/json; charset=utf-8' }
            Invoke-RestMethod @a
        }
    }
    $h = @{ Authorization = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($secret.user + ':' + $secret.app_password)); 'OCS-APIRequest' = 'true'; Accept = 'application/json' }
    $enc = New-Object Text.UTF8Encoding $false
    $json = { param($o) $j = ConvertTo-Json -InputObject $o -Compress -Depth 5; $enc.GetBytes([regex]::Replace($j, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })) }
    $call = {
        param($method, $uri, $body)
        try { & $http $method $uri $h $body }
        catch {
            $code = 0; try { $code = [int]$_.Exception.Response.StatusCode } catch { }
            throw $(if ($code) { "deck $method failed HTTP $code" } else { "deck $method failed: no response" })   # no message from the exception: it could echo the request
        }
    }
    if ($commentFile) {
        # Only a plain file directly inside a delivery directory (written there by the command): never an arbitrary path.
        $null = Assert-DeliveryDir ([IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($commentFile))) $root
        $it = Get-Item -LiteralPath $commentFile -Force -ErrorAction SilentlyContinue
        if ($null -eq $it -or $it.PSIsContainer -or ($it.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'comment file is not a file inside a delivery directory' }
        $text = [IO.File]::ReadAllText($commentFile, $enc).Trim()
        if (-not $text) { throw 'comment file is empty' }
        if ($text.Length -gt 1000) { $n = 1000; if ([char]::IsHighSurrogate($text[$n - 1])) { $n-- }; $text = $text.Substring(0, $n) }
        $null = & $call 'POST' "$ref/ocs/v2.php/apps/deck/api/v1.0/cards/$card/comments" (& $json ([ordered]@{ message = $text; parentId = $null }))
        return "Comment posted on card $card"
    }
    $board = [string](Get-ProfileProp $tr 'board')
    if ($board -notmatch '^\d{1,12}\z') { throw 'tracker board (id) missing in the profile' }
    $sts = Get-ProfileProp $tr 'states'
    $want = $null
    foreach ($k in 'start', 'delivered') { $v = [string](Get-ProfileProp $sts $k); if ($v -and $toStack -ceq $v) { $want = $v; break } }
    if (-not $want) { throw '-ToStack must equal states.start or states.delivered of the profile' }
    $base = "$ref/index.php/apps/deck/api/v1.0/boards/$board/stacks"
    $stacks = @(@(& $call 'GET' $base $null) | ForEach-Object { $_ })   # pwsh 7 Invoke-RestMethod emits a JSON array as one object: flatten
    $dest = @($stacks | Where-Object { [string]$_.title -ceq $want }); $src = @($stacks | Where-Object { @($_.cards | Where-Object { [int64]$_.id -eq [int64]$card }).Count -gt 0 })
    if ($dest.Count -ne 1) { throw "stack not found or ambiguous: $want" }
    if ($src.Count -ne 1) { throw "card $card not found in the board stacks" }
    if ([int64]$src[0].id -eq [int64]$dest[0].id) { return "Card $card is already in $want" }
    # The route's {stackId} wins over the body on the server: it must be the destination, or the card is only reordered in place
    # (seen on a real Nextcloud: 200, "modified", card not moved). The docs call it the current stack.
    $null = & $call 'PUT' "$base/$($dest[0].id)/cards/$card/reorder" (& $json ([ordered]@{ order = 0; stackId = [int64]$dest[0].id }))
    return "Card $card moved to $want"
}

# One profile check. ExitCode: 0 passed/skipped, 1 failed/timeout/unavailable, 3 invalid (Status 'invalid': unknown check, bad/unapproved profile, cwd outside root or through a link; nothing run).
# The profile file is read once: the same bytes are hashed (approval), parsed and validated, so a rewrite in between cannot change what runs.
# cmd[0] is never resolved against the check's cwd. A bare name is looked up on PATH; a relative path ('tools/x.ps1') goes through
# Get-Command, which resolves it against PowerShell's current location (the project root when launched as documented), so it can
# run a project file: accepted, the profile is approved. Prefer {php}/{node}/... or an absolute path.
# Tail = last 40 lines of stdout then stderr, ASCII only, lines cut at 500 chars, total at 8 KB; the command's output is untrusted data.
function Invoke-ProfileCheck([string]$root, [string]$check, [scriptblock]$runner, [string]$claudeHome = '') {
    if (-not $runner) { $runner = { param($f, $a, $w, $t) Invoke-External $f $a $w $t } }
    if (-not $claudeHome) { $claudeHome = Get-ClaudeHome }
    $res = { param($st, $req, $code, $sec, $tail) [pscustomobject]@{ Check = $check; Status = $st; Required = [bool]$req; ExitCode = $code; Seconds = $sec; Tail = $tail } }
    if (@('test', 'format', 'static', 'build', 'audit') -cnotcontains $check) { return & $res 'invalid' $false 3 0 "unknown check '$check' (valid: test, format, static, build, audit)" }
    $pp = Join-Path $root '.enesi/progetto.json'
    $bytes = $null; try { if (Test-Path -LiteralPath $pp -PathType Leaf) { $bytes = [IO.File]::ReadAllBytes($pp) } } catch { }
    $prof = $null
    if ($null -ne $bytes) { try { $prof = ([Text.Encoding]::UTF8.GetString($bytes).TrimStart([char]0xFEFF) | ConvertFrom-Json -ErrorAction Stop) } catch { } }
    if ($null -eq $prof -or @(Test-EnesiProfile $prof).Count -gt 0) { return & $res 'invalid' $false 3 0 'profile missing or invalid' }
    if (-not (Test-ProfileApproved $root $claudeHome (Get-BytesHash $bytes))) { return & $res 'invalid' $false 3 0 'profile not approved on this machine' }
    $e = Get-ProfileProp (Get-ProfileProp $prof 'verify') $check
    $cmd = Get-ProfileProp $e 'cmd'
    if ($null -eq $cmd) { return & $res 'skipped' $false 0 0 '' }
    $req = [bool](Get-ProfileProp $e 'required')
    $file = [string]$cmd[0]
    if ($file -cmatch '^\{(php|composer|node|npm)\}$') { $file = Resolve-ToolPath $Matches[1] $root $claudeHome }
    $cwd = [string](Get-ProfileProp $e 'cwd'); $wd = if ($cwd) { Join-Path $root $cwd } else { $root }
    # shortcut: links below the root are refused outright (even ones pointing inside it); the root itself may be reached through links.
    $cur = $root
    foreach ($seg in @($cwd -split '[\\/]' | Where-Object { $_ -and $_ -ne '.' })) {
        $cur = Join-Path $cur $seg
        $it = Get-Item -LiteralPath $cur -Force -ErrorAction SilentlyContinue
        if ($null -eq $it) { break }   # missing dir: the runner reports it
        if ($it.LinkType -or ($it.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return & $res 'invalid' $false 3 0 'cwd goes through a symbolic link or junction' }
    }
    $to = Get-ProfileProp $e 'timeout'; $timeout = if ($null -ne $to) { [int]$to } else { 540 }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $r = & $runner $file ([string[]]@($cmd | Select-Object -Skip 1)) $wd $timeout
    $sec = [math]::Round($sw.Elapsed.TotalSeconds, 1)
    $text = ([string]$r.Stdout) + $(if ($r.Stderr) { "`n" + [string]$r.Stderr } else { '' })
    $ls = @($text -split "`r?`n" | Where-Object { $_ -ne '' } | Select-Object -Last 40 | ForEach-Object { if ($_.Length -gt 500) { $_.Substring(0, 497) + '...' } else { $_ } })
    $tail = ($ls -join "`n") -replace '[^\x09\x20-\x7E\n]', '?'
    if ($tail.Length -gt 8192) { $tail = $tail.Substring($tail.Length - 8192) }
    if (-not $r.Found) { return & $res 'unavailable' $req 1 $sec $tail }
    if ($r.TimedOut) { return & $res 'timeout' $req 1 $sec $tail }
    if ($r.ExitCode -ne 0) { return & $res 'failed' $req 1 $sec $tail }
    return & $res 'passed' $req 0 $sec $tail
}
