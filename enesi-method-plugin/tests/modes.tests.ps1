$script:Req = Get-Content -Raw (Join-Path $root 'requirements.json') | ConvertFrom-Json
function New-Home([bool]$graphifySkill = $true, [bool]$cavemanSkill = $false) {
    $h = Join-Path ([IO.Path]::GetTempPath()) ("enesi h " + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $h -Force | Out-Null
    if ($graphifySkill) { New-Item -ItemType Directory -Path (Join-Path $h 'skills/graphify') -Force | Out-Null; Set-Content (Join-Path $h 'skills/graphify/SKILL.md') 'x' }
    if ($cavemanSkill) { New-Item -ItemType Directory -Path (Join-Path $h 'skills/caveman') -Force | Out-Null; Set-Content (Join-Path $h 'skills/caveman/SKILL.md') 'x' }
    return $h
}
$script:GoodList = '[{"id":"egm@egm","version":"0.2.0","scope":"user","enabled":true},{"id":"claude-code-setup@claude-plugins-official","version":"1.0.0","scope":"user","enabled":true}]'
# Fake runner: behaviour chosen per program through a hashtable captured by closure.
function New-Runner([string]$list, [bool]$graphify = $true, [bool]$rtk = $true, [string]$gstderr = '', [switch]$timeout) {
    $cfg = @{ list = $list; g = $graphify; r = $rtk; ge = $gstderr; t = [bool]$timeout }
    return {
        param($f, $a, $w, $t)
        $o = { param($found, $code, $out, $err, $to) [pscustomobject]@{ Found = $found; TimedOut = $to; ExitCode = $code; Stdout = $out; Stderr = $err } }
        if ("$f" -like '*claude*') {
            if ($cfg.t) { return & $o $true -1 '' '' $true }
            return & $o $true 0 $cfg.list '' $false
        }
        if ("$f" -eq 'graphify') { if ($cfg.g) { return & $o $true 0 '1.0' $cfg.ge $false } else { return & $o $false -1 '' '' $false } }
        if ("$f" -eq 'rtk') { if ($cfg.r) { return & $o $true 0 'ok' '' $false } else { return & $o $false -1 '' '' $false } }
        if ("$f" -eq 'markitdown-mcp') { if ($cfg.r) { return & $o $true 0 'ok' '' $false } else { return & $o $false -1 '' '' $false } }
        throw "unexpected program $f"
    }.GetNewClosure()
}
$script:Boom = { throw 'runner must not be called' }
$script:MethodIn = '{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"enesi-method:tdd"}}'

Test-Case 'modes: check compliant exit 0' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Check' '' 'x' (New-Runner $script:GoodList) $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'
}
Test-Case 'modes: check missing requirement shows own OS commands only' {
    $h = New-Home $false; $r = Invoke-EnesiCheck 'Check' '' 'x' (New-Runner $script:GoodList $false) $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 1 $r.ExitCode 'ExitCode'
    Assert-True ($r.Stdout -like '*brew install uv*') 'mac cmd'
    Assert-True ($r.Stdout -notlike '*winget install astral-sh.uv*') 'no windows cmd'
    $h = New-Home $false; $r = Invoke-EnesiCheck 'Check' '' 'x' (New-Runner $script:GoodList $false) $h 'windows'; Remove-Item -Recurse -Force $h
    Assert-True ($r.Stdout -like '*winget install astral-sh.uv*') 'win cmd'; Assert-True ($r.Stdout -notlike '*brew install uv*') 'no mac cmd'
}
Test-Case 'modes: check lists missing recommended without changing exit code' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Check' '' 'x' (New-Runner $script:GoodList $true $false) $h 'windows'; Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'
    Assert-True ($r.Stdout -like '*Recommended (optional)*') 'section'
    Assert-True ($r.Stdout -like '*ponytail*' -and $r.Stdout -like '*winget install rtk-ai.rtk*') 'items'
    Assert-True ($r.Stdout -like '*uv tool install markitdown-mcp*') 'markitdown'; Assert-True ($r.Stdout -like '*SessionEnd hook errors*') 'caveman note'; Assert-True ($r.Stdout -like '*Git Bash*') 'superpowers windows note'
}
Test-Case 'modes: installed recommended are not listed' {
    $l = '[{"id":"egm@egm","version":"0.2.0","scope":"user","enabled":true},{"id":"claude-code-setup@claude-plugins-official","version":"1.0.0","scope":"user","enabled":true},{"id":"ponytail@other","version":"1.0.0","scope":"user","enabled":true},{"id":"superpowers@x","version":"1.0.0","scope":"user","enabled":true}]'
    $h = New-Home $true $true; $r = Invoke-EnesiCheck 'Check' '' 'x' (New-Runner $l) $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-True ($r.Stdout -notlike '*ponytail*' -and $r.Stdout -notlike '*caveman*' -and $r.Stdout -notlike '*rtk*' -and $r.Stdout -notlike '*markitdown*' -and $r.Stdout -notlike '*superpowers*') "Stdout [$($r.Stdout)]"
}
Test-Case 'modes: hook non compliant' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Hook' '' 'x' (New-Runner '[]') $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'
    Assert-True ($r.Stdout -like '*do not run these commands*') 'text'; Assert-True ($r.Stdout -notlike '*Recommended*') 'no recommended'
}
Test-Case 'modes: hook compliant is silent' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Hook' '' 'x' (New-Runner $script:GoodList $true $false) $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-Equal '' $r.Stdout 'Stdout'
}
Test-Case 'modes: gate ignores non method calls without running anything' {
    $r = Invoke-EnesiCheck 'Gate' '{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"other:x"}}' 'x' $script:Boom 'x' 'mac'
    Assert-Equal 0 $r.ExitCode 'ExitCode'
}
Test-Case 'modes: gate blocks method call when not compliant' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Gate' $script:MethodIn 'x' (New-Runner '[]') $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 2 $r.ExitCode 'ExitCode'; Assert-True ($r.Stderr -like '*not installed*') 'reason'; Assert-True ($r.Stderr -like '*/enesi-method:check*') 'pointer'
}
Test-Case 'modes: gate blocks on timeout and on invalid json' {
    $h = New-Home
    $r = Invoke-EnesiCheck 'Gate' $script:MethodIn 'x' (New-Runner '' -timeout) $h 'mac'; Assert-Equal 2 $r.ExitCode 'timeout'
    $r = Invoke-EnesiCheck 'Gate' $script:MethodIn 'x' (New-Runner 'not json') $h 'mac'; Assert-Equal 2 $r.ExitCode 'bad json'
    Remove-Item -Recurse -Force $h
}
Test-Case 'modes: gate lets a drift warning through' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Gate' $script:MethodIn 'x' (New-Runner $script:GoodList $true $true 'warning: skill is from graphify 0.1') $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'
}
Test-Case 'modes: gate with unreadable input exits 0 with a warning' {
    $r = Invoke-EnesiCheck 'Gate' 'not json' 'x' $script:Boom 'x' 'mac'
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stderr.Length -gt 0) 'warning'
}
Test-Case 'modes: output is ASCII only' {
    $h = New-Home $false
    foreach ($m in 'Check', 'Hook', 'Gate') {
        foreach ($os in 'mac', 'windows') {
            $r = Invoke-EnesiCheck $m $script:MethodIn 'x' (New-Runner '[]' $false $false) $h $os
            Assert-True (($r.Stdout + $r.Stderr) -cmatch '^[\x00-\x7F]*$') "$m $os ascii"
        }
    }
    Remove-Item -Recurse -Force $h
}
Test-Case 'modes: hook exits 0 with a message when the runner throws' {
    $h = New-Home
    $r = Invoke-EnesiCheck 'Hook' '' 'x' { param($f, $a, $w, $t) if ("$f" -eq 'graphify') { throw 'boom' }; [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 0; Stdout = '[]'; Stderr = '' } } $h 'mac'
    Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stdout -like '*/enesi-method:check*') 'Stdout'
    Assert-True (($r.Stdout + $r.Stderr) -cmatch '^[\x00-\x7F]*$') 'ascii'
}

$script:ObsList = $script:GoodList.TrimEnd(']') + ',{"id":"laravel-method@enesi-claude-skills","version":"1.0.0","scope":"user","enabled":true}]'
Test-Case 'check.ps1 Check: obsolete plugin -> requirements OK plus warning, exit 0' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Check' '' 'x' (New-Runner $script:ObsList) $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'
    Assert-True ($r.Stdout -like '*requirements: OK*' -and $r.Stdout -like '*Warning: laravel-method@enesi-claude-skills : obsolete*claude plugin uninstall laravel-method@enesi-claude-skills --scope user*') "Stdout [$($r.Stdout)]"
}
Test-Case 'check.ps1 Hook: obsolete plugin -> warning on stdout, exit 0' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Hook' '' 'x' (New-Runner $script:ObsList) $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'
    Assert-True ($r.Stdout -like 'enesi-method warning: laravel-method@enesi-claude-skills : obsolete*' -and $r.Stdout -notlike '*NOT met*') "Stdout [$($r.Stdout)]"
    Assert-True ($r.Stdout -like '*Show these commands to the user and do not run these commands yourself.*') "Stdout [$($r.Stdout)]"
}
Test-Case 'check.ps1 Gate: obsolete only -> exit 0, warning on stderr' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Gate' $script:MethodIn 'x' (New-Runner $script:ObsList) $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'
    Assert-True ($r.Stderr -like '*enesi-method warning: laravel-method@enesi-claude-skills : obsolete*') "Stderr [$($r.Stderr)]"
}
Test-Case 'check: plugin list unreadable -> no obsolete warning' {
    $h = New-Home
    $r = Invoke-EnesiCheck 'Check' '' 'x' { param($f, $a, $w, $t) if ("$f" -like '*claude*') { return [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 1; Stdout = ''; Stderr = 'x' } }; [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 0; Stdout = '1.0'; Stderr = '' } } $h 'mac'
    Remove-Item -Recurse -Force $h
    Assert-True ($r.Stdout -notlike '*obsolete*') "Stdout [$($r.Stdout)]"
}

$script:UserIn = '{"hook_event_name":"UserPromptExpansion","command_name":"enesi-method:onboarding","prompt":"/enesi-method:onboarding"}'
Test-Case 'gate: command typed by the user -> Italian message for the user, plugin names, no instructions for Claude' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Gate' $script:UserIn 'x' (New-Runner '[]') $h 'mac'; Remove-Item -Recurse -Force $h
    $e = [string][char]0xE8
    Assert-Equal 2 $r.ExitCode 'blocked'
    Assert-True ($r.Stderr -like ('*Il metodo Enesi non ' + $e + ' ancora pronto su questa macchina*')) "intro [$($r.Stderr)]"
    Assert-True ($r.Stderr -like '*/enesi-method:onboarding*') 'command named'
    Assert-True ($r.Stderr -like '*EGM (Elephant Goldfish Model): non installato*') 'friendly name'
    Assert-True ($r.Stderr -like '*claude plugin install egm@egm*') 'install command'
    Assert-True ($r.Stderr -like '*riavvia Claude Code*') 'restart hint'
    Assert-True ($r.Stderr -notlike '*Show these commands*' -and $r.Stderr -notlike '*NOT met*') 'no text for Claude'
}
Test-Case 'gate: skill launched by Claude -> message for Claude unchanged' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Gate' $script:MethodIn 'x' (New-Runner '[]') $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-True ($r.Stderr -like '*requirements are NOT met*' -and $r.Stderr -like '*Show these commands to the user*') "claude text [$($r.Stderr)]"
}
Test-Case 'gate: old copy, disabled plugin and graphify problems in Italian' {
    $p = Get-UserProblem 'egm@egm : version 0.1.1 is below 0.2.0 (scope local, path /p/x); remove it with: cd "/p/x"; claude plugin uninstall egm@egm --scope local' @{ 'egm@egm' = 'EGM' }
    Assert-True ($p -like '*EGM: copia vecchia (versione 0.1.1, serve almeno 0.2.0)*' -and $p -like '*cd "/p/x"; claude plugin uninstall egm@egm --scope local*') "old [$p]"
    $p = Get-UserProblem 'egm@egm : not enabled' @{ 'egm@egm' = 'EGM' }
    Assert-True ($p -like '*EGM: installato ma disattivato*claude plugin enable egm@egm*') "disabled [$p]"
    Assert-Equal 'Graphify: non installato' (Get-UserProblem 'graphify not found' @{}) 'graphify'
    Assert-Equal 'qualcosa di nuovo' (Get-UserProblem 'qualcosa di nuovo' @{}) 'fallback'
}
