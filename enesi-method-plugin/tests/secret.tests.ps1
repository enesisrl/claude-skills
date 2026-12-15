# Uses New-Site (detect), New-Home (modes), Invoke-ModeChild (onboarding-modes).
$script:DeckPw = 'pw-Secr3t-' + [guid]::NewGuid().ToString('N')
$script:DeckIn = '{"deck":{"user":"mario","app_password":"' + $script:DeckPw + '"}}'

Test-Case 'secret: saved by check.ps1 Secret, read back, never in profile or output' {
    $d = New-Site @{ 'artisan' = 'x'; '.git/HEAD' = 'x' }; $h = New-Home
    $loc = Join-Path $h 'enesi-method/locale.json'
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $loc) | Out-Null
    [IO.File]::WriteAllText($loc, '{"tools":{"php":"/g/php"}}')
    $r = Invoke-ModeChild 'Secret' $script:DeckIn $d $h
    $s = Get-LocalSecret $d $h 'deck'; $php = Resolve-ToolPath 'php' $d $h
    $det = Invoke-ModeChild 'Detect' '' $d $h
    $chk = Invoke-EnesiCheck 'Check' '' $d (New-Runner $script:GoodList) $h 'mac'
    $hook = Invoke-EnesiCheck 'Hook' '' $d (New-Runner $script:GoodList) $h 'mac'
    $mode = ''; if ((Get-CurrentOs) -ne 'windows') { $mode = (& stat -f '%Lp' (Join-Path $h 'enesi-method/secrets.json') 2>$null); if (-not $mode) { $mode = (& stat -c '%a' (Join-Path $h 'enesi-method/secrets.json')) } }
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $r.ExitCode "ExitCode [$($r.Stderr)]"
    Assert-Equal 'mario' $s.user 'user'; Assert-Equal $script:DeckPw $s.app_password 'password'
    Assert-Equal '/g/php' $php 'other entries kept'
    foreach ($o in @($r.Stdout, $r.Stderr, $det.Stdout, $det.Stderr, $chk.Stdout, $chk.Stderr, $hook.Stdout)) { Assert-True ("$o" -notlike "*$script:DeckPw*") 'not echoed' }
    if ((Get-CurrentOs) -ne 'windows') { Assert-Equal '600' "$mode".Trim() 'mode 600' }
}
Test-Case 'secret: not stored in the profile, invalid input refused' {
    $d = New-Site @{}; $h = New-Home
    Write-EnesiProfile $d ([pscustomobject]@{ schema = 1; stack = 'other'; root_app = '.'; verify = [pscustomobject]@{}; onboarded_with = 'x' }) | Out-Null
    $r = Invoke-ModeChild 'Secret' $script:DeckIn $d $h
    $prof = [IO.File]::ReadAllText((Join-Path $d '.enesi/progetto.json'))
    $bad = Invoke-ModeChild 'Secret' '{"deck":{"user":"mario"}}' $d $h
    $bad2 = Invoke-ModeChild 'Secret' '{"jira":{"user":"a","app_password":"b"}}' $d $h
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $r.ExitCode 'saved'; Assert-True ($prof -notlike "*$script:DeckPw*" -and $prof -notlike '*app_password*') 'profile clean'
    Assert-Equal 1 $bad.ExitCode 'missing password'; Assert-Equal 1 $bad2.ExitCode 'unknown name'
}

Test-Case 'secret: lives in secrets.json, not locale.json; mode 600; output clean' {
    $d = New-Site @{}; $h = New-Home
    $loc = Join-Path $h 'enesi-method/locale.json'; $sec = Join-Path $h 'enesi-method/secrets.json'
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $loc) | Out-Null
    [IO.File]::WriteAllText($loc, '{"tools":{"php":"/g/php"}}')
    $r = Invoke-ModeChild 'Secret' $script:DeckIn $d $h
    $locText = [IO.File]::ReadAllText($loc); $secText = [IO.File]::ReadAllText($sec)
    $s = Get-LocalSecret $d $h 'deck'
    $mode = ''; if ((Get-CurrentOs) -ne 'windows') { $mode = (& stat -f '%Lp' $sec 2>$null); if (-not $mode) { $mode = (& stat -c '%a' $sec) } }
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $r.ExitCode "ExitCode [$($r.Stderr)]"
    Assert-True ($locText -notlike "*$script:DeckPw*" -and $locText -notlike '*deck*') 'locale.json clean'
    Assert-True ($secText -like "*$script:DeckPw*") 'in secrets.json'; Assert-Equal $script:DeckPw $s.app_password 'read back'
    Assert-True ("$($r.Stdout)$($r.Stderr)" -notlike "*$script:DeckPw*") 'not echoed'
    if ((Get-CurrentOs) -ne 'windows') { Assert-Equal '600' "$mode".Trim() 'mode 600' }
}
Test-Case 'secret: Get-LocalSecret ignores a deck key in locale.json' {
    $d = New-Site @{}; $h = New-Home; $k = Get-RootKey $d
    New-Item -ItemType Directory -Force -Path (Join-Path $h 'enesi-method') | Out-Null
    [IO.File]::WriteAllText((Join-Path $h 'enesi-method/locale.json'), (@{ projects = @{ $k = @{ deck = @{ user = 'u'; app_password = 'p' } } } } | ConvertTo-Json -Depth 6))
    $s = Get-LocalSecret $d $h 'deck'; Remove-Item -Recurse -Force $d, $h
    Assert-True ($null -eq $s) 'only secrets.json is read'
}
Test-Case 'secret: legacy deck in locale.json is moved by -Mode Secret' {
    $d = New-Site @{}; $h = New-Home; $k = Get-RootKey $d
    $loc = Join-Path $h 'enesi-method/locale.json'
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $loc) | Out-Null
    [IO.File]::WriteAllText($loc, (@{ tools = @{ php = '/g/php' }; projects = @{ $k = @{ php = '/p/php'; deck = @{ user = 'old'; app_password = 'oldpw' } }; '/other/x' = @{ deck = @{ user = 'o2'; app_password = 'pw2' } } } } | ConvertTo-Json -Depth 6))
    $r = Invoke-ModeChild 'Secret' $script:DeckIn $d $h
    $locText = [IO.File]::ReadAllText($loc); $s = Get-LocalSecret $d $h 'deck'; $o2 = Get-LocalSecret '/other/x' $h 'deck'
    $php = Resolve-ToolPath 'php' $d $h
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $r.ExitCode "ExitCode [$($r.Stderr)]"
    Assert-True ($locText -notlike '*deck*' -and $locText -notlike '*pw*') 'removed from locale.json'
    Assert-Equal '/p/php' $php 'tool paths kept'; Assert-Equal 'mario' $s.user 'new value wins'; Assert-Equal 'o2' $o2.user 'other root moved'
}
Test-Case 'secret: 0-byte locale.json and secrets.json are treated as empty' {
    $d = New-Site @{}; $h = New-Home
    $dir = Join-Path $h 'enesi-method'; New-Item -ItemType Directory -Force -Path $dir | Out-Null
    [IO.File]::WriteAllText((Join-Path $dir 'locale.json'), ''); [IO.File]::WriteAllText((Join-Path $dir 'secrets.json'), '')
    $before = Get-LocalSecret $d $h 'deck'; $php = Resolve-ToolPath 'php' $d $h
    $r = Invoke-ModeChild 'Secret' $script:DeckIn $d $h
    $s = Get-LocalSecret $d $h 'deck'
    Remove-Item -Recurse -Force $d, $h
    Assert-True ($null -eq $before) 'empty secrets'; Assert-Equal 'php' $php 'empty locale'
    Assert-Equal 0 $r.ExitCode "ExitCode [$($r.Stderr)]"; Assert-Equal 'mario' $s.user 'saved over 0-byte'
}
