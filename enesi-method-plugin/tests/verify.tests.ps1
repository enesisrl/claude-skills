# Verify: Invoke-ProfileCheck with a fake runner, plus real processes through check.ps1 -Mode Verify.
function New-VerifyEnv($verify, [bool]$approve = $true) {
    $b = Join-Path ([IO.Path]::GetTempPath()) ("enesi vf " + [guid]::NewGuid().ToString('N'))
    $root = Join-Path $b 'site'; New-Item -ItemType Directory -Path $root | Out-Null
    Write-EnesiProfile $root ([pscustomobject]@{ schema = 1; stack = 'laravel'; root_app = '.'; verify = $verify; onboarded_with = 'enesi-method 0.2.0' }) | Out-Null
    $h = Join-Path $b 'home'
    if ($approve) { Save-ProfileApproval $root $h }
    [pscustomobject]@{ B = $b; Root = $root; Home = $h }
}
function New-FakeRunner($result) {
    $calls = New-Object System.Collections.ArrayList; $script:VfCalls = $calls
    $r = $result
    { param($f, $a, $w, $t) $null = $calls.Add(@{ f = $f; a = $a; w = $w; t = $t }); $r }.GetNewClosure()
}
function New-RunResult($found, $timedOut, $code, $out, $err) { [pscustomobject]@{ Found = $found; TimedOut = $timedOut; ExitCode = $code; Stdout = $out; Stderr = $err } }
function New-Chk($cmd, $cwd = '.', $req = $true, $timeout = $null) {
    $o = [ordered]@{ cmd = $cmd; cwd = $cwd; required = $req }; if ($null -ne $timeout) { $o.timeout = $timeout }; [pscustomobject]$o
}

Test-Case 'verify: not approved -> exit 3, runner never called' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test')) }) $false
    $run = New-FakeRunner (New-RunResult $true $false 0 '' '')
    $r = Invoke-ProfileCheck $e.Root 'test' $run $e.Home
    Assert-Equal 3 $r.ExitCode 'exit'; Assert-Equal 0 $script:VfCalls.Count 'calls'
}
Test-Case 'verify: edited profile after approval -> exit 3' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test')) })
    Add-Content -LiteralPath (Join-Path $e.Root '.enesi/progetto.json') -Value ' '
    $run = New-FakeRunner (New-RunResult $true $false 0 '' '')
    Assert-Equal 3 (Invoke-ProfileCheck $e.Root 'test' $run $e.Home).ExitCode 'exit'; Assert-Equal 0 $script:VfCalls.Count 'calls'
}
Test-Case 'verify: unknown check name -> exit 3, runner never called' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test')) })
    $run = New-FakeRunner (New-RunResult $true $false 0 '' '')
    $r = Invoke-ProfileCheck $e.Root 'deploy' $run $e.Home
    Assert-Equal 3 $r.ExitCode 'exit'; Assert-True ($r.Tail -like '*unknown check*') 'message'; Assert-Equal 0 $script:VfCalls.Count 'calls'
}
Test-Case 'verify: null check -> skipped exit 0, runner not called' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test')); audit = $null })
    $run = New-FakeRunner (New-RunResult $true $false 0 '' '')
    $r = Invoke-ProfileCheck $e.Root 'audit' $run $e.Home
    Assert-Equal 'skipped' $r.Status 'status'; Assert-Equal 0 $r.ExitCode 'exit'; Assert-Equal 0 $script:VfCalls.Count 'calls'
}
Test-Case 'verify: exit 0 -> passed; placeholder resolved, cwd and default timeout applied' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test') 'private') })
    $d = Join-Path $e.Home 'enesi-method'; New-Item -ItemType Directory -Force -Path $d | Out-Null
    $lj = [pscustomobject]@{ projects = [pscustomobject]@{ ([string]$e.Root) = [pscustomobject]@{ php = '/opt/php8' } } } | ConvertTo-Json -Depth 5
    [IO.File]::WriteAllText((Join-Path $d 'locale.json'), $lj)
    $run = New-FakeRunner (New-RunResult $true $false 0 'ok' '')
    $r = Invoke-ProfileCheck $e.Root 'test' $run $e.Home
    Assert-Equal 'passed' $r.Status 'status'; Assert-Equal 0 $r.ExitCode 'exit'; Assert-True $r.Required 'required'
    $c = $script:VfCalls[0]
    Assert-Equal '/opt/php8' $c.f 'php'; Assert-Equal 'artisan|test' ($c.a -join '|') 'args'
    Assert-Equal (Join-Path $e.Root 'private') $c.w 'cwd'; Assert-Equal 540 $c.t 'timeout'
}
Test-Case 'verify: profile timeout is passed on' {
    $e = New-VerifyEnv ([pscustomobject]@{ build = (New-Chk @('{npm}', 'run', 'build') '.' $false 900) })
    $run = New-FakeRunner (New-RunResult $true $false 0 '' '')
    $r = Invoke-ProfileCheck $e.Root 'build' $run $e.Home
    Assert-Equal 900 $script:VfCalls[0].t 'timeout'; Assert-True (-not $r.Required) 'optional'
}
Test-Case 'verify: exit != 0 -> failed, 1; not found -> unavailable, 1; timeout -> timeout, 1' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test')) })
    $r = Invoke-ProfileCheck $e.Root 'test' (New-FakeRunner (New-RunResult $true $false 2 'o' 'e')) $e.Home
    Assert-Equal 'failed' $r.Status 'failed'; Assert-Equal 1 $r.ExitCode 'failed exit'
    $r = Invoke-ProfileCheck $e.Root 'test' (New-FakeRunner (New-RunResult $false $false -1 '' 'nope')) $e.Home
    Assert-Equal 'unavailable' $r.Status 'unavailable'; Assert-Equal 1 $r.ExitCode 'unavailable exit'
    $r = Invoke-ProfileCheck $e.Root 'test' (New-FakeRunner (New-RunResult $true $true -1 'partial' '')) $e.Home
    Assert-Equal 'timeout' $r.Status 'timeout'; Assert-Equal 1 $r.ExitCode 'timeout exit'; Assert-Equal 'partial' $r.Tail 'partial output kept'
}
Test-Case 'verify: tail is the last 40 lines (stdout then stderr), ASCII only' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test')) })
    $out = ((1..60 | ForEach-Object { "line$_" }) -join "`n")
    $r = Invoke-ProfileCheck $e.Root 'test' (New-FakeRunner (New-RunResult $true $false 1 $out ("err " + [char]0xE8))) $e.Home
    $l = @($r.Tail -split "`n")
    Assert-Equal 40 $l.Count 'count'; Assert-Equal 'line22' $l[0] 'first'; Assert-Equal 'err ?' $l[39] 'last, sanitized'
}

function Invoke-VerifyChild([string]$check, $e) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = (Get-Process -Id $PID).Path
    $psi.Arguments = "-NoProfile -File `"$(Join-Path $root 'scripts/check.ps1')`" -Mode Verify -Check $check"
    $psi.UseShellExecute = $false; $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.WorkingDirectory = [IO.Path]::GetTempPath()
    $psi.EnvironmentVariables['CLAUDE_PROJECT_DIR'] = $e.Root; $psi.EnvironmentVariables['CLAUDE_CONFIG_DIR'] = $e.Home
    $p = [Diagnostics.Process]::Start($psi)
    $so = $p.StandardOutput.ReadToEndAsync(); $se = $p.StandardError.ReadToEndAsync()   # stdin left open: the script must not read it
    if (-not $p.WaitForExit(60000)) { $p.Kill(); throw 'check.ps1 hung' }
    [pscustomobject]@{ ExitCode = $p.ExitCode; Stdout = $so.Result; Stderr = $se.Result }
}
Test-Case 'check.ps1 Verify: real process exiting 1 -> failed, status line, exit 1' {
    $ps = (Get-Process -Id $PID).Path
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @($ps, '-NoProfile', '-Command', 'Write-Output hello-out; exit 1')) })
    $r = Invoke-VerifyChild 'test' $e
    Assert-Equal 1 $r.ExitCode "exit [$($r.Stderr)]"
    Assert-True ($r.Stdout -cmatch '^check=test status=failed required=true exit=1 seconds=\d+(\.\d+)?\r?\n') "status line [$($r.Stdout)]"
    Assert-True ($r.Stdout -like '*hello-out*') 'tail'
}
Test-Case 'check.ps1 Verify: real process exiting 0 -> passed; unapproved -> exit 3' {
    $ps = (Get-Process -Id $PID).Path
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @($ps, '-NoProfile', '-Command', 'exit 0')) })
    $r = Invoke-VerifyChild 'test' $e
    Assert-Equal 0 $r.ExitCode 'exit'; Assert-True ($r.Stdout -like 'check=test status=passed*') 'line'
    $e2 = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @($ps, '-NoProfile', '-Command', 'exit 0')) }) $false
    Assert-Equal 3 (Invoke-VerifyChild 'test' $e2).ExitCode 'unapproved'
}

Test-Case 'verify: profile rewritten while the runner is called -> the executed cmd comes from the approved bytes' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test')) })
    $pp = Join-Path $e.Root '.enesi/progetto.json'; $orig = [IO.File]::ReadAllText($pp)
    $calls = New-Object System.Collections.ArrayList; $script:VfCalls = $calls
    $run = { param($f, $a, $w, $t) $null = $calls.Add($f + '|' + ($a -join ' ')); [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 0; Stdout = ''; Stderr = '' } }.GetNewClosure()
    $r = Invoke-ProfileCheck $e.Root 'test' $run $e.Home
    [IO.File]::WriteAllText($pp, $orig.Replace('artisan', 'evil'))
    Assert-Equal 'php|artisan test' $calls[0] 'executed cmd'
    # and the hash helper agrees with the file hash
    Assert-Equal (Get-ProfileHash $e.Root) (Get-BytesHash ([IO.File]::ReadAllBytes($pp))) 'bytes hash'
    Assert-True (-not (Test-ProfileApproved $e.Root $e.Home)) 'edited file no longer approved'
    Assert-True (Test-ProfileApproved $e.Root $e.Home (Get-BytesHash ([Text.Encoding]::UTF8.GetBytes($orig)))) 'explicit hash'
}
Test-Case 'verify: cwd through a symbolic link -> invalid exit 3, nothing run' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test') 'lnk') })
    $outside = Join-Path $e.B 'outside'; New-Item -ItemType Directory -Path $outside | Out-Null
    $ok = $true; try { New-Item -ItemType SymbolicLink -Path (Join-Path $e.Root 'lnk') -Target $outside -ErrorAction Stop | Out-Null } catch { $ok = $false }
    if (-not $ok) { Write-Host 'SKIP symlink not creatable'; return }
    $run = New-FakeRunner (New-RunResult $true $false 0 '' '')
    $r = Invoke-ProfileCheck $e.Root 'test' $run $e.Home
    Assert-Equal 3 $r.ExitCode 'exit'; Assert-Equal 'invalid' $r.Status 'status'; Assert-Equal 0 $script:VfCalls.Count 'calls'
}
Test-Case 'verify: tail lines cut at 500 chars, total at 8 KB' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('{php}', 'artisan', 'test')) })
    $r = Invoke-ProfileCheck $e.Root 'test' (New-FakeRunner (New-RunResult $true $false 1 ('x' * 2000) '')) $e.Home
    Assert-Equal 500 $r.Tail.Length 'line cap'; Assert-True ($r.Tail.EndsWith('...')) 'ellipsis'
    $out = ((1..40 | ForEach-Object { 'y' * 400 }) -join "`n")
    $r = Invoke-ProfileCheck $e.Root 'test' (New-FakeRunner (New-RunResult $true $false 1 $out '')) $e.Home
    Assert-Equal 8192 $r.Tail.Length 'total cap'
}
Test-Case 'verify: relative cmd[0] is not resolved against cwd (unavailable with the real runner)' {
    $e = New-VerifyEnv ([pscustomobject]@{ test = (New-Chk @('tools/x.ps1') '.') })
    New-Item -ItemType Directory -Path (Join-Path $e.Root 'tools') | Out-Null
    [IO.File]::WriteAllText((Join-Path $e.Root 'tools/x.ps1'), 'exit 0')
    $r = Invoke-ProfileCheck $e.Root 'test' $null $e.Home
    Assert-Equal 'unavailable' $r.Status 'status'; Assert-Equal 1 $r.ExitCode 'exit'
}
