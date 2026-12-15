function New-Site([hashtable]$files) {
    $d = Join-Path ([IO.Path]::GetTempPath()) ("enesi site " + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $d | Out-Null
    foreach ($k in $files.Keys) {
        $p = Join-Path $d $k; New-Item -ItemType Directory -Force -Path (Split-Path -Parent $p) | Out-Null
        Set-Content -LiteralPath $p -Value $files[$k]
    }
    return $d
}
$script:CoreReq = '{"require":{"enesisrl/laravel-master-core":"^13"}}'

Test-Case 'detect: master-laravel with core in require' {
    $d = New-Site @{ 'private/artisan' = 'x'; 'private/composer.json' = $script:CoreReq }
    $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-Equal 'master-laravel' $s.Stack 'Stack'; Assert-Equal 'private' $s.RootApp 'RootApp'
}
Test-Case 'detect: core only in autoload is not master-laravel' {
    $d = New-Site @{ 'private/artisan' = 'x'; 'private/composer.json' = '{"autoload":{"psr-4":{"enesisrl\\laravel-master-core\\":"src/"}},"name":"enesisrl/laravel-master-core"}' }
    $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-Equal 'other' $s.Stack 'Stack'
}
Test-Case 'detect: laravel, legacy, other, new' {
    $d = New-Site @{ 'artisan' = 'x' }; $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-Equal 'laravel' $s.Stack 'laravel'; Assert-Equal '.' $s.RootApp 'RootApp'
    $d = New-Site @{ 'admin/config.inc' = 'x' }; $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-Equal 'master-legacy' $s.Stack 'legacy'
    $d = New-Site @{ 'index.php' = 'x' }; $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-Equal 'other' $s.Stack 'other'; Assert-True (-not $s.IsNew) 'not new'
    $d = New-Site @{}; $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-True $s.IsNew 'IsNew'
}
Test-Case 'detect: master-laravel candidates' {
    $d = New-Site @{ 'private/artisan' = 'x'; 'private/composer.json' = $script:CoreReq; 'private/vendor/bin/pint' = 'x'; 'private/phpstan.neon.dist' = 'x'
        'private/package.json' = '{"scripts":{"build":"vite build"}}' }
    $c = (Get-SiteInfo $d).Candidates; Remove-Item -Recurse -Force $d
    Assert-Equal '{php}|artisan|test' ($c.test.cmd -join '|') 'test cmd'; Assert-Equal 'private' $c.test.cwd 'test cwd'; Assert-True $c.test.required 'test required'
    Assert-Equal '{composer}|audit' ($c.audit.cmd -join '|') 'audit'; Assert-True $c.audit.required 'audit required'
    Assert-Equal '{php}|vendor/bin/pint|--test' ($c.format.cmd -join '|') 'format'; Assert-True (-not $c.format.required) 'format optional'
    Assert-Equal '{php}|vendor/bin/phpstan|analyse' ($c.static.cmd -join '|') 'static'
    Assert-Equal '{npm}|run|build' ($c.build.cmd -join '|') 'build'; Assert-Equal 'private' $c.build.cwd 'build cwd'
}
Test-Case 'detect: missing pint and phpstan give null and a warning' {
    $d = New-Site @{ 'private/artisan' = 'x'; 'private/composer.json' = $script:CoreReq }
    $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-True ($null -eq $s.Candidates.format) 'format null'; Assert-True ($null -eq $s.Candidates.static) 'static null'
    Assert-True (@($s.Warnings | Where-Object { $_ -match 'pint' }).Count -ge 1) 'pint warning'
}
Test-Case 'detect: laravel candidates use cwd dot' {
    $d = New-Site @{ 'artisan' = 'x' }
    $c = (Get-SiteInfo $d).Candidates; Remove-Item -Recurse -Force $d
    Assert-Equal '.' $c.test.cwd 'cwd'; Assert-Equal '.' $c.audit.cwd 'audit cwd'
}
Test-Case 'detect: package.json placeholder test is ignored, real test used on other' {
    $d = New-Site @{ 'package.json' = '{"scripts":{"test":"echo \"Error: no test specified\" && exit 1"}}' }
    $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-True ($null -eq $s.Candidates.test) 'no test'
    $d = New-Site @{ 'package.json' = '{"scripts":{"test":"vitest run"}}' }
    $c = (Get-SiteInfo $d).Candidates; Remove-Item -Recurse -Force $d
    Assert-Equal '{npm}|test' ($c.test.cmd -join '|') 'cmd'; Assert-Equal '.' $c.test.cwd 'cwd'; Assert-True $c.test.required 'required'
}
Test-Case 'detect: laravel version from composer.lock' {
    $d = New-Site @{ 'composer.lock' = '{"packages":[{"name":"laravel/framework","version":"v12.41.1"}]}' }
    $v = Get-LaravelVersion $d; Remove-Item -Recurse -Force $d
    Assert-Equal '12.41.1' $v 'version'
    Assert-True ($null -eq (Get-LaravelVersion (Join-Path ([IO.Path]::GetTempPath()) 'enesi-nope'))) 'absent'
}
Test-Case 'detect: boost installed and root configured' {
    $cfg = "<?php return ['guidelines_path' => dirname(base_path()).'/CLAUDE.md', 'mcp_config_path' => dirname(base_path()).'/.mcp.json', 'skills_path' => '../.claude/skills'];"
    $d = New-Site @{ 'private/artisan' = 'x'; 'private/composer.json' = $script:CoreReq; 'private/config/boost.php' = $cfg
        'private/composer.lock' = '{"packages":[{"name":"laravel/boost","version":"v1.0.0"}]}' }
    $b = (Get-SiteInfo $d).Boost; Remove-Item -Recurse -Force $d
    Assert-True $b.Installed 'Installed'; Assert-True $b.RootConfigured 'RootConfigured'
}
Test-Case 'detect: boost without skills_path needs completion' {
    $cfg = "<?php return ['guidelines_path' => dirname(base_path()).'/CLAUDE.md', 'mcp_config_path' => dirname(base_path()).'/.mcp.json'];"
    $d = New-Site @{ 'private/artisan' = 'x'; 'private/composer.json' = $script:CoreReq; 'private/config/boost.php' = $cfg }
    $b = (Get-SiteInfo $d).Boost; Remove-Item -Recurse -Force $d
    Assert-True (-not $b.RootConfigured) 'RootConfigured'
}
Test-Case 'detect: invalid composer.json warns without throwing' {
    $d = New-Site @{ 'artisan' = 'x'; 'composer.json' = '{ not json' }
    $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-True (@($s.Warnings | Where-Object { $_ -match 'composer.json' }).Count -ge 1) 'warnings'
}
Test-Case 'detect: IsNew ignores README, .gitignore, .enesi; code markers make it not new' {
    $d = New-Site @{ 'README.md' = 'x'; '.gitignore' = 'x'; '.enesi/note.txt' = 'x' }; $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-True $s.IsNew 'readme only'
    $d = New-Site @{ 'private/artisan' = 'x' }; $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-True (-not $s.IsNew) 'private/artisan'
    $d = New-Site @{ 'private/index.php' = 'x' }; $s = Get-SiteInfo $d; Remove-Item -Recurse -Force $d
    Assert-True (-not $s.IsNew) 'private/index.php'
}
Test-Case 'detect: nonexistent root does not throw' {
    $s = Get-SiteInfo (Join-Path ([IO.Path]::GetTempPath()) 'enesi-no-such-root')
    Assert-Equal 'other' $s.Stack 'Stack'; Assert-True (@($s.Warnings | Where-Object { $_ -match 'root not found' }).Count -eq 1) 'warning'
}
Test-Case 'detect: unreadable boost.php, .git/config and private/ never throw' {
    if ((Get-CurrentOs) -eq 'windows') { return }
    $d = New-Site @{ 'artisan' = 'x'; 'config/boost.php' = 'x'; '.git/config' = 'x'; 'private/a.txt' = 'x' }
    $locked = @('config/boost.php', '.git/config', 'private') | ForEach-Object { Join-Path $d $_ }
    foreach ($f in $locked) { & chmod 000 $f }
    & chmod 300 $locked[2]   # private/: traversable but not listable
    try { $s = Get-SiteInfo $d; $err = '' } catch { $err = $_.Exception.Message }
    foreach ($f in $locked) { & chmod 755 $f }
    Remove-Item -Recurse -Force $d
    Assert-Equal '' $err 'no throw'; Assert-Equal 'laravel' $s.Stack 'Stack'
    Assert-True (@($s.Warnings | Where-Object { $_ -like '*boost.php*' }).Count -gt 0) "warning [$($s.Warnings -join '|')]"
}
