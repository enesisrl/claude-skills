# Regression tests from the final whole-branch review.
function New-ScratchPlugin([string]$libExtra = '') {
    $d = Join-Path ([IO.Path]::GetTempPath()) ("enesi p " + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path (Join-Path $d 'scripts') -Force | Out-Null
    Copy-Item (Join-Path $root 'scripts/*.ps1') (Join-Path $d 'scripts')
    Set-Content -Path (Join-Path $d 'requirements.json') -Value '{ corrupt'
    if ($libExtra) { Add-Content -Path (Join-Path $d 'scripts/lib.ps1') -Value $libExtra }
    return $d
}
function Invoke-CheckChild([string]$plugin, [string]$mode, [string]$stdin) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = (Get-Process -Id $PID).Path
    $psi.Arguments = "-NoProfile -File `"$(Join-Path $plugin 'scripts/check.ps1')`" -Mode $mode"
    $psi.UseShellExecute = $false; $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.WorkingDirectory = [IO.Path]::GetTempPath()
    $p = [Diagnostics.Process]::Start($psi)
    $so = $p.StandardOutput.ReadToEndAsync(); $se = $p.StandardError.ReadToEndAsync()
    $p.StandardInput.Write($stdin); $p.StandardInput.Close()
    $p.WaitForExit(60000) | Out-Null
    return [pscustomobject]@{ ExitCode = $p.ExitCode; Stdout = $so.Result; Stderr = $se.Result }
}

Test-Case 'external: bare name is never resolved in the current directory' {
    $d = Join-Path ([IO.Path]::GetTempPath()) ("enesi c " + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $d | Out-Null
    $n = 'enesi-cwd-fake-tool'
    Set-Content -Path (Join-Path $d $n) -Value "#!/bin/sh`necho hi"; Set-Content -Path (Join-Path $d "$n.ps1") -Value 'Write-Output hi'
    if (Get-Command chmod -ErrorAction SilentlyContinue) { & chmod +x (Join-Path $d $n) }
    Push-Location $d
    try { $r = Invoke-External $n @() '' 10 } finally { Pop-Location; Remove-Item -Recurse -Force $d }
    Assert-True (-not $r.Found) 'Found'
}
Test-Case 'check.ps1 corrupt requirements: Gate non-method fails open' {
    $d = New-ScratchPlugin
    $r = Invoke-CheckChild $d 'Gate' '{"tool_input":{"skill":"other:x"}}'; Remove-Item -Recurse -Force $d
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stderr.Length -gt 0) 'stderr message'
}
Test-Case 'check.ps1 corrupt requirements: Hook speaks on stdout, exit 0' {
    $d = New-ScratchPlugin
    $r = Invoke-CheckChild $d 'Hook' ''; Remove-Item -Recurse -Force $d
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stdout -like '*/enesi-method:check*') "Stdout [$($r.Stdout)]"
}
Test-Case 'check.ps1 corrupt requirements: Check exits 1' {
    $d = New-ScratchPlugin
    $r = Invoke-CheckChild $d 'Check' ''; Remove-Item -Recurse -Force $d
    Assert-Equal 1 $r.ExitCode 'ExitCode'
}
Test-Case 'check.ps1 output is ASCII even for a non-ASCII message' {
    $d = New-ScratchPlugin 'function Invoke-EnesiCheck { throw ("caf " + [char]0xE8) }'
    $r = Invoke-CheckChild $d 'Check' ''; Remove-Item -Recurse -Force $d
    Assert-True ($r.Stderr -match 'caf \?') "Stderr [$($r.Stderr)]"; Assert-True ($r.Stderr -notmatch '[^\x00-\x7F]') 'ascii'
}
Test-Case 'requirements: every plugin min parses' {
    foreach ($p in $script:Req.plugins) { Assert-True ($null -ne (Get-NumericVersion $p.min)) "min of $($p.id)" }
}
Test-Case 'plugin rule: unparseable min is a problem, not a pass' {
    $t = $false
    try { Test-PluginRule @([pscustomobject]@{ id = 'egm@egm'; version = '0.1.0'; enabled = $true; scope = 'user' }) 'egm@egm' '0.2' | Out-Null } catch { $t = $true }
    Assert-True $t 'threw'
}
Test-Case 'modes: unreadable plugin list shows plugin recommendations as not verifiable' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Check' '' 'x' (New-Runner $script:GoodList -timeout) $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-True ($r.Stdout -like '*ponytail: not verifiable*') "Stdout [$($r.Stdout)]"
    Assert-True ($r.Stdout -notlike '*claude plugin install ponytail*') 'no install cmd'
}
Test-Case 'modes: hook with unreadable plugin list points to the check command' {
    $h = New-Home; $r = Invoke-EnesiCheck 'Hook' '' 'x' (New-Runner $script:GoodList -timeout) $h 'mac'; Remove-Item -Recurse -Force $h
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stdout -like '*/enesi-method:check*') "Stdout [$($r.Stdout)]"
}
