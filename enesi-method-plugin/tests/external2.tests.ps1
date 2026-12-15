# Invoke-External: stdin closed, partial output and tree kill on timeout; verify.<check>.timeout in the profile.
$script:PsExe = (Get-Process -Id $PID).Path
function New-TempDir { $d = Join-Path ([IO.Path]::GetTempPath()) ("enesi t " + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $d | Out-Null; return $d }
function New-Profile([hashtable]$over = @{}) {
    $p = [ordered]@{
        schema = 1; stack = 'laravel'; root_app = '.'
        verify = [ordered]@{ test = $null; format = $null; static = $null; build = $null; audit = $null }
        onboarded_with = 'enesi-method 0.2.0'
    }
    foreach ($k in $over.Keys) { $p[$k] = $over[$k] }
    return [pscustomobject]$p
}
function New-FakeChild([string]$dir, [string]$name, [string[]]$unixLines, [string[]]$winLines) {
    if ((Get-CurrentOs) -eq 'windows') {
        $f = Join-Path $dir "$name.cmd"; [IO.File]::WriteAllText($f, (($winLines -join "`r`n") + "`r`n"))
    } else {
        $f = Join-Path $dir "$name.sh"; [IO.File]::WriteAllText($f, ("#!/bin/sh`n" + ($unixLines -join "`n") + "`n"))
        $null = & chmod 755 $f
    }
    return $f
}

Test-Case 'external2: stdin is closed (child reading stdin ends at once)' {
    $d = New-TempDir
    try {
        $f = New-FakeChild $d 'readin' @('cat; echo done') @('@echo off', 'sort', 'echo done')
        $r = Invoke-External $f @() '' 5
    } finally { Remove-Item -Recurse -Force $d }
    Assert-True (-not $r.TimedOut) 'TimedOut'; Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stdout -like '*done*') "Stdout [$($r.Stdout)]"
}

Test-Case 'external2: timeout returns partial output and kills the grandchild' {
    $d = New-TempDir
    try {
        $pidFile = Join-Path $d 'pid.txt'
        Set-Content -LiteralPath (Join-Path $d 'grand.ps1') -Value 'Set-Content -LiteralPath $args[0] -Value $PID; Start-Sleep 60'
        $grand = Join-Path $d 'grand.ps1'
        $f = New-FakeChild $d 'tree' @('echo partial', "`"$script:PsExe`" -NoProfile -ExecutionPolicy Bypass -File `"$grand`" `"$pidFile`" &", 'wait') @('@echo off', 'echo partial', "`"$script:PsExe`" -NoProfile -ExecutionPolicy Bypass -File `"$grand`" `"$pidFile`"")
        $r = Invoke-External $f @() '' 20   # a cold PowerShell grandchild can take >6 s to start on a slow VM
        Assert-True $r.TimedOut 'TimedOut'; Assert-True ($r.Stdout -like '*partial*') "partial [$($r.Stdout)]"
        Assert-True (Test-Path -LiteralPath $pidFile) 'grandchild never started (slow machine?)'
        $gp = [int]([IO.File]::ReadAllText($pidFile).Trim())
        $alive = $true
        for ($i = 0; $i -lt 20 -and $alive; $i++) { $alive = [bool](Get-Process -Id $gp -ErrorAction SilentlyContinue); if ($alive) { Start-Sleep -Milliseconds 200 } }
        if ($alive) { Stop-Process -Id $gp -Force -ErrorAction SilentlyContinue }
        Assert-True (-not $alive) 'grandchild still alive'
    } finally { Remove-Item -Recurse -Force $d -ErrorAction SilentlyContinue }
}

Test-Case 'external2: extra environment variables reach the child' {
    $d = New-TempDir
    try {
        $f = New-FakeChild $d 'env' @('echo "v=$ENESI_PROBE_VAR"') @('@echo off', 'echo v=%ENESI_PROBE_VAR%')
        $r = Invoke-External $f @() '' 10 @{ ENESI_PROBE_VAR = 'x y' }
        $r0 = Invoke-External $f @() '' 10
    } finally { Remove-Item -Recurse -Force $d }
    Assert-True ($r.Stdout -like '*v=x y*') "with [$($r.Stdout)]"; Assert-True ($r0.Stdout -notlike '*x y*') "without [$($r0.Stdout)]"
}

if ((Get-CurrentOs) -ne 'windows') {
Test-Case 'external2: timeout kills a grandchild that ignores TERM' {
    $d = New-TempDir
    try {
        $pidFile = Join-Path $d 'pid.txt'
        $f = New-FakeChild $d 'stubborn' @("sh -c 'trap `"`" TERM; echo `$`$ > `"$pidFile`"; while :; do sleep 1; done' &", 'wait') @()
        $r = Invoke-External $f @() '' 3
        Assert-True $r.TimedOut 'TimedOut'; Assert-True (Test-Path -LiteralPath $pidFile) 'grandchild never started'
        $gp = [int]([IO.File]::ReadAllText($pidFile).Trim())
        $alive = $true
        for ($i = 0; $i -lt 10 -and $alive; $i++) { $alive = [bool](Get-Process -Id $gp -ErrorAction SilentlyContinue); if ($alive) { Start-Sleep -Milliseconds 200 } }
        if ($alive) { Stop-Process -Id $gp -Force -ErrorAction SilentlyContinue }
        Assert-True (-not $alive) 'grandchild still alive'
    } finally { Remove-Item -Recurse -Force $d -ErrorAction SilentlyContinue }
}
}

function Test-Timeout($t) {
    $e = [pscustomobject]@{ cmd = @('{php}', 'a'); cwd = '.'; required = $false; timeout = $t }
    @(Test-EnesiProfile (New-Profile @{ verify = [pscustomobject]@{ test = $e } }))
}
Test-Case 'profile: timeout must be an integer 1..3600' {
    foreach ($bad in 0, '60', 4000, -5, 1.5, $true) { Assert-True ((Test-Timeout $bad).Count -gt 0) "timeout [$bad]" }
    foreach ($ok in 1, 600, 3600) { Assert-Equal 0 (Test-Timeout $ok).Count "timeout [$ok]" }
}
Test-Case 'profile: timeout is preserved, absent stays absent' {
    $e = [pscustomobject]@{ cmd = @('{php}', 'a'); cwd = '.'; required = $false; timeout = 600 }
    $j = (ConvertTo-EnesiProfileText (New-Profile @{ verify = [pscustomobject]@{ test = $e } })) | ConvertFrom-Json
    Assert-Equal 600 $j.verify.test.timeout 'timeout'
    $e2 = [pscustomobject]@{ cmd = @('{php}', 'a'); cwd = '.'; required = $false }
    $j2 = (ConvertTo-EnesiProfileText (New-Profile @{ verify = [pscustomobject]@{ test = $e2 } })) | ConvertFrom-Json
    Assert-True ($null -eq $j2.verify.test.PSObject.Properties['timeout']) 'no timeout key'
}
