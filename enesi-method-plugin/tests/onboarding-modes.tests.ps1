# Uses New-Runner/New-Home/$script:GoodList (modes.tests.ps1) and New-Site/$script:CoreReq (detect.tests.ps1).
$script:MasterEntry = ',{"id":"master-laravel-enesi-plugin@enesi-master","version":"1.5.0","scope":"user","enabled":true}]'
$script:MasterList = $script:GoodList.TrimEnd(']') + $script:MasterEntry
$script:MasterFiles = @{ 'private/artisan' = 'x'; 'private/composer.json' = $script:CoreReq }
$script:WarnText = 'This project is not onboarded: run /enesi-method:onboarding.'
$script:UnapprovedText = "The project profile .enesi/progetto.json is new or changed and not approved on this machine: run /enesi-method:onboarding and choose 'configura questa macchina'."
$script:ProfJson = '{"schema":1,"stack":"laravel","root_app":".","verify":{"test":{"cmd":["{php}","artisan","test"],"cwd":".","required":true}},"onboarded_with":"1.0.0"}'
$script:OnboardIn = '{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"enesi-method:onboarding"}}'
$script:DemoIn = '{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"enesi-method:demo"}}'

function Invoke-ModeChild([string]$mode, [string]$stdin, [string]$projDir, [string]$claudeDir, [string]$extra = '') {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = (Get-Process -Id $PID).Path
    $psi.Arguments = "-NoProfile -File `"$(Join-Path $root 'scripts/check.ps1')`" -Mode $mode $extra"
    $psi.UseShellExecute = $false; $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.StandardOutputEncoding = [Text.Encoding]::UTF8
    $psi.WorkingDirectory = [IO.Path]::GetTempPath()
    $psi.EnvironmentVariables['CLAUDE_PROJECT_DIR'] = $projDir
    $psi.EnvironmentVariables['CLAUDE_CONFIG_DIR'] = $claudeDir
    $p = [Diagnostics.Process]::Start($psi)
    $so = $p.StandardOutput.ReadToEndAsync(); $se = $p.StandardError.ReadToEndAsync()
    $p.StandardInput.Write($stdin); $p.StandardInput.Close()
    $p.WaitForExit(60000) | Out-Null
    return [pscustomobject]@{ ExitCode = $p.ExitCode; Stdout = $so.Result; Stderr = $se.Result }
}

Test-Case 'onboarding hook: warns only with .git and no profile, also when compliant' {
    $h = New-Home; $run = New-Runner $script:GoodList
    $d = New-Site @{ '.git/HEAD' = 'x' }; $r = Invoke-EnesiCheck 'Hook' '' $d $run $h 'mac'; Remove-Item -Recurse -Force $d
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stdout -like "*$script:WarnText*") "Stdout [$($r.Stdout)]"
    $d = New-Site @{ 'index.php' = 'x' }; $r = Invoke-EnesiCheck 'Hook' '' $d $run $h 'mac'; Remove-Item -Recurse -Force $d
    Assert-Equal '' $r.Stdout 'no .git'
    $d = New-Site @{ '.git/HEAD' = 'x'; '.enesi/progetto.json' = $script:ProfJson }; Save-ProfileApproval $d $h
    $r = Invoke-EnesiCheck 'Hook' '' $d $run $h 'mac'; Remove-Item -Recurse -Force $d
    Assert-Equal '' $r.Stdout 'with approved profile'
    Remove-Item -Recurse -Force $h
}
Test-Case 'onboarding hook: warning is added to the unmet-requirements text' {
    $h = New-Home; $d = New-Site @{ '.git/HEAD' = 'x' }
    $r = Invoke-EnesiCheck 'Hook' '' $d (New-Runner '[]') $h 'mac'; Remove-Item -Recurse -Force $d, $h
    Assert-True ($r.Stdout -like '*NOT met*' -and $r.Stdout -like "*$script:WarnText*") "Stdout [$($r.Stdout)]"
}
Test-Case 'master requirement: check and hook on master-laravel without the plugin' {
    $h = New-Home; $d = New-Site $script:MasterFiles
    foreach ($m in 'Check', 'Hook') {
        $r = Invoke-EnesiCheck $m '' $d (New-Runner $script:GoodList) $h 'mac'
        Assert-True ($r.Stdout -like '*master-laravel-enesi-plugin@enesi-master : not installed*') "$m problem [$($r.Stdout)]"
        Assert-True ($r.Stdout -like '*git clone https://github.com/enesisrl/master-laravel-claude-plugin*' -and $r.Stdout -like '*install.sh*') "$m install"
    }
    $r = Invoke-EnesiCheck 'Check' '' $d (New-Runner $script:MasterList) $h 'mac'; Assert-Equal 0 $r.ExitCode 'with plugin'
    $old = $script:MasterList.Replace('1.5.0', '1.4.0')
    $r = Invoke-EnesiCheck 'Check' '' $d (New-Runner $old) $h 'mac'
    Assert-Equal 1 $r.ExitCode 'master 1.4.0'
    Assert-True ($r.Stdout -like '*is below 1.5.0*claude plugin uninstall master-laravel-enesi-plugin@enesi-master --scope user*') "below [$($r.Stdout)]"
    Remove-Item -Recurse -Force $d, $h
}
Test-Case 'master requirement: not asked on a plain laravel root' {
    $h = New-Home; $d = New-Site @{ 'artisan' = 'x' }
    $r = Invoke-EnesiCheck 'Check' '' $d (New-Runner $script:GoodList) $h 'mac'; Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stdout -notlike '*master-laravel-enesi-plugin*') 'no master problem'
}
Test-Case 'master requirement: gate blocks demo, lets onboarding through' {
    $h = New-Home; $d = New-Site $script:MasterFiles; $run = New-Runner $script:GoodList
    $r = Invoke-EnesiCheck 'Gate' $script:DemoIn $d $run $h 'mac'; Assert-Equal 2 $r.ExitCode 'demo'
    $r = Invoke-EnesiCheck 'Gate' $script:OnboardIn $d $run $h 'mac'; Assert-Equal 0 $r.ExitCode 'onboarding'
    Remove-Item -Recurse -Force $d, $h
}
Test-Case 'master requirement: stack comes from the profile when valid, else from detection' {
    $h = New-Home; $run = New-Runner $script:GoodList
    $d = New-Site ($script:MasterFiles + @{ '.enesi/progetto.json' = $script:ProfJson })   # profile says laravel
    $r = Invoke-EnesiCheck 'Check' '' $d $run $h 'mac'; Remove-Item -Recurse -Force $d
    Assert-Equal 0 $r.ExitCode 'profile laravel wins'
    $d = New-Site ($script:MasterFiles + @{ '.enesi/progetto.json' = '{bad' })
    $r = Invoke-EnesiCheck 'Check' '' $d $run $h 'mac'; Remove-Item -Recurse -Force $d
    Assert-Equal 1 $r.ExitCode 'invalid profile falls back to detection'
    $d = New-Site @{ 'artisan' = 'x'; '.enesi/progetto.json' = $script:ProfJson.Replace('"laravel"', '"master-laravel"') }
    $r = Invoke-EnesiCheck 'Check' '' $d $run $h 'mac'; Remove-Item -Recurse -Force $d, $h
    Assert-Equal 1 $r.ExitCode 'profile master-laravel wins over detected laravel'
}
Test-Case 'check.ps1 Profile: writes and approves a valid profile' {
    $d = New-Site @{ 'artisan' = 'x' }; $h = New-Home
    $r = Invoke-ModeChild 'Profile' $script:ProfJson $d $h
    $ok = (Test-Path -LiteralPath (Join-Path $d '.enesi/progetto.json')) -and (Test-ProfileApproved $d $h)
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $r.ExitCode "ExitCode [$($r.Stderr)]"; Assert-True ($r.Stdout -like 'Profile written: *progetto.json*') "Stdout [$($r.Stdout)]"; Assert-True $ok 'written and approved'
}
Test-Case 'check.ps1 Profile: JSON piped in-process with & (PowerShell tool form)' {
    $d = New-Site @{ 'artisan' = 'x' }; $h = New-Home
    $savedP = $env:CLAUDE_PROJECT_DIR; $savedC = $env:CLAUDE_CONFIG_DIR
    try { $env:CLAUDE_PROJECT_DIR = $d; $env:CLAUDE_CONFIG_DIR = $h; $null = $script:ProfJson | & (Join-Path $root 'scripts/check.ps1') -Mode Profile; $code = $LASTEXITCODE }
    finally { $env:CLAUDE_PROJECT_DIR = $savedP; $env:CLAUDE_CONFIG_DIR = $savedC }
    $ok = (Test-Path -LiteralPath (Join-Path $d '.enesi/progetto.json')) -and (Test-ProfileApproved $d $h)
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $code 'ExitCode'; Assert-True $ok 'written and approved'
}
Test-Case 'check.ps1 Profile: stdin to -Command "& script" (hooks.json form)' {
    $d = New-Site @{ 'artisan' = 'x' }; $h = New-Home
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = (Get-Process -Id $PID).Path
    $psi.Arguments = "-NoProfile -Command `"& '$(Join-Path $root 'scripts/check.ps1')' -Mode Profile; exit `$LASTEXITCODE`""
    $psi.UseShellExecute = $false; $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.WorkingDirectory = [IO.Path]::GetTempPath()
    $psi.EnvironmentVariables['CLAUDE_PROJECT_DIR'] = $d; $psi.EnvironmentVariables['CLAUDE_CONFIG_DIR'] = $h
    $p = [Diagnostics.Process]::Start($psi); $so = $p.StandardOutput.ReadToEndAsync(); $se = $p.StandardError.ReadToEndAsync()
    $p.StandardInput.Write($script:ProfJson); $p.StandardInput.Close(); $p.WaitForExit(60000) | Out-Null
    $ok = (Test-Path -LiteralPath (Join-Path $d '.enesi/progetto.json')) -and (Test-ProfileApproved $d $h)
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $p.ExitCode "ExitCode [$($se.Result)]"; Assert-True ($so.Result -like 'Profile written: *') "Stdout [$($so.Result)]"; Assert-True $ok 'written and approved'
}
Test-Case 'check.ps1 Profile: invalid profile exits 1 and writes nothing' {
    $d = New-Site @{ 'artisan' = 'x' }; $h = New-Home
    $r = Invoke-ModeChild 'Profile' $script:ProfJson.Replace('"cwd":"."', '"cwd":".."') $d $h
    $w = Test-Path -LiteralPath (Join-Path $d '.enesi'); $a = Test-Path -LiteralPath (Join-Path $h 'enesi-method')
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 1 $r.ExitCode 'ExitCode'; Assert-True ($r.Stderr -like '*cwd*') "Stderr [$($r.Stderr)]"; Assert-True (-not $w -and -not $a) 'nothing written'
}
Test-Case 'check.ps1 Detect: JSON with Stack, UTF-8; unreadable root exits 1' {
    $d = New-Site @{ 'artisan' = 'x' }; $h = New-Home
    $r = Invoke-ModeChild 'Detect' '' $d $h; Remove-Item -Recurse -Force $d
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-Equal 'laravel' ($r.Stdout | ConvertFrom-Json).Stack 'Stack'
    $e = [string]([char]0xE8)
    $d = New-Site @{ ("a" + $e + "/artisan") = 'x' }; $r = Invoke-ModeChild 'Detect' '' (Join-Path $d ("a" + $e)); Remove-Item -Recurse -Force $d
    Assert-Equal 0 $r.ExitCode 'non-ascii root'
    $r = Invoke-ModeChild 'Detect' '' (Join-Path $d 'missing') $h; Remove-Item -Recurse -Force $h
    Assert-Equal 1 $r.ExitCode 'missing root'
}
Test-Case 'onboarding hook: profile not approved or changed after approval gives the approval notice' {
    $h = New-Home; $run = New-Runner $script:GoodList
    foreach ($files in @(@{ '.enesi/progetto.json' = $script:ProfJson }, @{ '.git/HEAD' = 'x'; '.enesi/progetto.json' = '{bad' })) {
        $d = New-Site $files; $r = Invoke-EnesiCheck 'Hook' '' $d $run $h 'mac'; Remove-Item -Recurse -Force $d
        Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-Equal ($script:UnapprovedText + "`n") $r.Stdout 'unapproved'
    }
    $d = New-Site @{ '.git/HEAD' = 'x'; '.enesi/progetto.json' = $script:ProfJson }; Save-ProfileApproval $d $h
    [IO.File]::WriteAllText((Join-Path $d '.enesi/progetto.json'), $script:ProfJson.Replace('"1.0.0"', '"1.0.1"'))
    $r = Invoke-EnesiCheck 'Hook' '' $d $run $h 'mac'; Remove-Item -Recurse -Force $d, $h
    Assert-True ($r.Stdout -like "*$script:UnapprovedText*") "changed [$($r.Stdout)]"
}
Test-Case 'onboarding hook: notice still printed when the check itself fails' {
    $h = New-Home; $boom = { param($f, $a, $w, $t) if ("$f" -like '*claude*') { return [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 0; Stdout = $script:GoodList; Stderr = '' } }; throw 'boom' }
    $d = New-Site @{ '.git/HEAD' = 'x' }; $r = Invoke-EnesiCheck 'Hook' '' $d $boom $h 'mac'; Remove-Item -Recurse -Force $d
    Assert-Equal 0 $r.ExitCode 'ExitCode'
    Assert-True ($r.Stdout -like '*could not verify*' -and $r.Stdout -like "*$script:WarnText*") "Stdout [$($r.Stdout)]"
    $d = New-Site @{ '.enesi/progetto.json' = $script:ProfJson }; $r = Invoke-EnesiCheck 'Hook' '' $d $boom $h 'mac'; Remove-Item -Recurse -Force $d, $h
    Assert-True ($r.Stdout -like "*$script:UnapprovedText*") "unapproved [$($r.Stdout)]"
}
Test-Case 'master requirement: listed together with missing base plugins' {
    $h = New-Home; $d = New-Site $script:MasterFiles
    $r = Invoke-EnesiCheck 'Check' '' $d (New-Runner '[]') $h 'mac'; Remove-Item -Recurse -Force $d, $h
    Assert-True ($r.Stdout -like '*egm@egm : not installed*') "base [$($r.Stdout)]"
    Assert-True ($r.Stdout -like '*master-laravel-enesi-plugin@enesi-master : not installed*') "master [$($r.Stdout)]"
}
Test-Case 'approval: survives a CRLF conversion of the profile' {
    $d = New-Site @{}; $h = New-Home
    $path = Write-EnesiProfile $d ($script:ProfJson | ConvertFrom-Json); Save-ProfileApproval $d $h
    [IO.File]::WriteAllText($path, ([IO.File]::ReadAllText($path) -replace "`r?`n", "`r`n"))
    $ok = Test-ProfileApproved $d $h; Remove-Item -Recurse -Force $d, $h
    Assert-True $ok 'approved after CRLF'
}
Test-Case 'check.ps1 Profile: identical content leaves the file bytes untouched' {
    $d = New-Site @{}; $h = New-Home
    $path = Write-EnesiProfile $d ($script:ProfJson | ConvertFrom-Json)
    [IO.File]::WriteAllText($path, ([IO.File]::ReadAllText($path) -replace "`r?`n", "`r`n")); $before = [IO.File]::ReadAllBytes($path)
    $r = Invoke-ModeChild 'Profile' $script:ProfJson $d $h
    $after = [IO.File]::ReadAllBytes($path); $ok = Test-ProfileApproved $d $h; Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $r.ExitCode "ExitCode [$($r.Stderr)]"
    Assert-Equal ([Convert]::ToBase64String($before)) ([Convert]::ToBase64String($after)) 'bytes'; Assert-True $ok 'approved'
}
Test-Case 'check.ps1 Profile: non-ASCII written as \uXXXX arrives decoded' {
    $d = New-Site @{}; $h = New-Home
    $in = $script:ProfJson.Replace('"onboarded_with"', '"tracker":{"type":"jira","ref":"P","states":{"start":"In lavorazione \u00e0"}},"onboarded_with"')
    $r = Invoke-ModeChild 'Profile' $in $d $h
    $p = Join-Path $d '.enesi/progetto.json'; $bytes = [IO.File]::ReadAllBytes($p); $back = [IO.File]::ReadAllText($p) | ConvertFrom-Json
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $r.ExitCode "ExitCode [$($r.Stderr)]"
    Assert-Equal ('In lavorazione ' + [char]0xE0) $back.tracker.states.start 'decoded'
    Assert-True ($bytes[0] -ne 0xEF) 'no BOM'
}
