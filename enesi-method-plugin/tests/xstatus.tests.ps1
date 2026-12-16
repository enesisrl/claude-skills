# -Mode Status: working tree check for /enesi-method:consegna, run by the script (a Bash hook such as RTK cannot rewrite it).
if ($script:HasGit) {
Test-Case 'check.ps1 Status: clean tree -> exit 0, "clean"' {
    $e = New-DeliveryEnv
    $r = Invoke-ModeChild 'Status' '' $e.Repo $e.Home
    Assert-Equal 0 $r.ExitCode 'exit'; Assert-True ($r.Stdout -like '*clean*') "out [$($r.Stdout)]"
}
Test-Case 'check.ps1 Status: modified and new files -> exit 1, listed' {
    $e = New-DeliveryEnv
    [IO.File]::WriteAllText((Join-Path $e.Repo 'a.txt'), 'changed'); [IO.File]::WriteAllText((Join-Path $e.Repo 'n.txt'), 'new')
    $r = Invoke-ModeChild 'Status' '' $e.Repo $e.Home
    Assert-Equal 1 $r.ExitCode 'exit'; Assert-True ($r.Stdout -like '*a.txt*' -and $r.Stdout -like '*n.txt*') "out [$($r.Stdout)]"
}
Test-Case 'check.ps1 Status: non-ASCII file name listed unquoted (ASCII output)' {
    $e = New-DeliveryEnv; $n = 'caff' + [char]0xE8 + '.txt'
    [IO.File]::WriteAllText((Join-Path $e.Repo $n), 'x')
    $r = Invoke-ModeChild 'Status' '' $e.Repo $e.Home
    Assert-Equal 1 $r.ExitCode 'exit'; Assert-True ($r.Stdout -like '*caff?.txt*' -and $r.Stdout -notlike '*\3*') "out [$($r.Stdout)]"
}
Test-Case 'check.ps1 Status: ignored delivery dir does not count' {
    $e = New-DeliveryEnv
    New-Item -ItemType Directory -Force -Path (Join-Path $e.Repo '.enesi/tmp/enesi-consegna-x') | Out-Null
    [IO.File]::WriteAllText((Join-Path $e.Repo '.enesi/tmp/.gitignore'), "*`n")
    [IO.File]::WriteAllText((Join-Path $e.Repo '.enesi/tmp/enesi-consegna-x/verifica.txt'), 'x')
    $r = Invoke-ModeChild 'Status' '' $e.Repo $e.Home
    Assert-Equal 0 $r.ExitCode "exit [$($r.Stdout)$($r.Stderr)]"
}
}
Test-Case 'check.ps1 Status: not a git repository -> exit 3' {
    $d = New-Site @{ 'index.php' = 'x' }; $h = New-Home
    $r = Invoke-ModeChild 'Status' '' $d $h
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 3 $r.ExitCode 'exit'
}
