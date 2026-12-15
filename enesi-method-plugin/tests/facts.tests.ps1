$script:PsExe = (Get-Process -Id $PID).Path
function New-TempDir { $d = Join-Path ([IO.Path]::GetTempPath()) ("enesi t " + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $d | Out-Null; return $d }

Test-Case 'external: timeout kills the child' {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $r = Invoke-External $script:PsExe @('-NoProfile', '-Command', 'Start-Sleep 5') '' 1
    Assert-True $r.TimedOut 'TimedOut'; Assert-True ($sw.Elapsed.TotalSeconds -lt 3) 'fast'
}
Test-Case 'external: stderr with exit 0 does not throw' {
    $r = Invoke-External $script:PsExe @('-NoProfile', '-Command', "[Console]::Error.Write('boom x'); exit 0") '' 20
    Assert-True $r.Found 'Found'; Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stderr -like '*boom x*') 'Stderr'
}
Test-Case 'external: missing program' {
    Assert-True (-not (Invoke-External 'enesi-no-such-program-xyz' @() '' 5).Found) 'Found'
}
Test-Case 'external: ps1 shim in a path with spaces' {
    $d = New-TempDir; $f = Join-Path $d 'shim.ps1'; Set-Content -Path $f -Value 'Write-Output "hi $($args[0])"'
    $r = Invoke-External $f @('a b') '' 20
    Remove-Item -Recurse -Force $d
    Assert-Equal 0 $r.ExitCode 'ExitCode'; Assert-True ($r.Stdout -like '*hi a b*') "Stdout [$($r.Stdout)] [$($r.Stderr)]"
}
Test-Case 'claude home: env override and default' {
    $old = $env:CLAUDE_CONFIG_DIR
    try {
        $env:CLAUDE_CONFIG_DIR = '/tmp/a b/.claude'; Assert-Equal '/tmp/a b/.claude' (Get-ClaudeHome) 'override'
        Remove-Item Env:CLAUDE_CONFIG_DIR; Assert-True ((Get-ClaudeHome).EndsWith('.claude')) 'default'
    } finally { if ($null -ne $old) { $env:CLAUDE_CONFIG_DIR = $old } else { Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue } }
}
Test-Case 'claude exe: falls back to ~/.local/bin' {
    $h = New-TempDir; $b = Join-Path $h '.local/bin'; New-Item -ItemType Directory -Path $b | Out-Null
    Set-Content -Path (Join-Path $b 'enesi-fake-cli.exe') -Value 'x'; Set-Content -Path (Join-Path $b 'enesi-fake-cli') -Value 'x'
    $p = Resolve-ClaudeExe $h 'enesi-fake-cli'; Remove-Item -Recurse -Force $h
    Assert-True ($p -like '*.local*enesi-fake-cli*') "path [$p]"
    Assert-Equal 'enesi-fake-cli-none' (Resolve-ClaudeExe $h 'enesi-fake-cli-none') 'no fallback'
}
Test-Case 'plugin entries: empty list' {
    $r = @(Get-PluginEntries 'x' { [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 0; Stdout = '[]'; Stderr = '' } })
    Assert-Equal 0 $r.Count 'Count'
}
Test-Case 'plugin entries: invalid json throws' {
    $t = $false
    try { Get-PluginEntries 'x' { [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 0; Stdout = 'non json'; Stderr = '' } } | Out-Null } catch { $t = $true }
    Assert-True $t 'threw'
}
Test-Case 'plugin entries: timeout throws' {
    $t = $false
    try { Get-PluginEntries 'x' { [pscustomobject]@{ Found = $true; TimedOut = $true; ExitCode = 0; Stdout = ''; Stderr = '' } } | Out-Null } catch { $t = $true }
    Assert-True $t 'threw'
}
Test-Case 'graphify: skill missing' {
    $h = New-TempDir
    $r = Test-Graphify $h { [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 0; Stdout = '1.0'; Stderr = '' } }
    Remove-Item -Recurse -Force $h
    Assert-True (-not $r.Ok) 'Ok'; Assert-True (($r.Problems -join '|') -like '*graphify skill missing*') 'problem'
}
Test-Case 'graphify: drift is a warning only' {
    $h = New-TempDir; $s = Join-Path $h 'skills/graphify'; New-Item -ItemType Directory -Path $s | Out-Null; Set-Content (Join-Path $s 'SKILL.md') 'x'
    $r = Test-Graphify $h { [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 0; Stdout = '1.0'; Stderr = 'warning: skill is from graphify 0.9' } }
    Remove-Item -Recurse -Force $h
    Assert-True $r.Ok 'Ok'; $w = $r.Warnings -join '|'
    Assert-True ($w -like '*uv tool upgrade graphifyy*') 'upgrade'; Assert-True ($w -notlike '*graphify install*') 'no install'
}
Test-Case 'external: grandchild holding the pipe cannot hang the call' {
    $cmd = "Start-Process '$($script:PsExe)' -ArgumentList '-NoProfile','-Command','Start-Sleep 8' -NoNewWindow; exit 0"
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $r = Invoke-External $script:PsExe @('-NoProfile', '-Command', $cmd) '' 20
    Assert-True ($sw.Elapsed.TotalSeconds -lt 6) "returned in $($sw.Elapsed.TotalSeconds)s"
    Assert-True $r.TimedOut 'TimedOut'; Assert-Equal 0 $r.ExitCode 'ExitCode'
}
