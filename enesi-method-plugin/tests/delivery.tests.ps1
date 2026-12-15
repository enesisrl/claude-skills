# Delivery state: real temporary git repositories with a local bare remote.
$script:HasGit = [bool](Get-Command git -CommandType Application -ErrorAction SilentlyContinue)
if (-not $script:HasGit) { Write-Host 'SKIP git not found (delivery tests)' }

function Invoke-G([string]$dir, [string[]]$a) {
    $null = & git -C $dir -c commit.gpgsign=false -c init.defaultBranch=main -c user.name=T -c user.email=t@example.com @a
    if ($LASTEXITCODE -ne 0) { throw "git $($a -join ' ') failed in $dir" }
}
function Add-Commit([string]$repo, [string]$file, [string]$text, [string]$msg) {
    $p = Join-Path $repo $file
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $p) | Out-Null
    [IO.File]::WriteAllText($p, $text, (New-Object Text.UTF8Encoding $false))
    Invoke-G $repo @('add', '-A'); Invoke-G $repo @('commit', '-q', '-m', $msg)
}
# Repo on main with the committed, approved profile; remote origin (bare) already holding main.
function New-DeliveryEnv([bool]$remote = $true) {
    $b = Join-Path ([IO.Path]::GetTempPath()) ("enesi dl " + [guid]::NewGuid().ToString('N'))
    $repo = Join-Path $b 'repo'; New-Item -ItemType Directory -Path $repo | Out-Null
    Invoke-G $repo @('init', '-q')
    Write-EnesiProfile $repo ([pscustomobject]@{ schema = 1; stack = 'laravel'; root_app = '.'; verify = [pscustomobject]@{}; onboarded_with = 'enesi-method 0.2.0' }) | Out-Null
    Add-Commit $repo 'a.txt' 'a' 'init'
    if ($remote) {
        $bare = Join-Path $b 'remote.git'
        Invoke-G $b @('init', '-q', '--bare', $bare)
        Invoke-G $repo @('remote', 'add', 'origin', $bare); Invoke-G $repo @('push', '-q', '-u', 'origin', 'main')
    }
    $h = Join-Path $b 'home'; Save-ProfileApproval $repo $h
    [pscustomobject]@{ B = $b; Repo = $repo; Home = $h; Out = (Join-Path $b 'out') }
}
function Get-DS($e, [string]$base = '') { Get-DeliveryState $e.Repo $null $e.Out $base $e.Home }

if ($script:HasGit) {
Test-Case 'delivery: new branch with 2 commits lists both, newest first' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    Add-Commit $e.Repo 'f1.txt' 'one' 'first'; Add-Commit $e.Repo 'f2.txt' 'two' "second`n`nbody line"
    $s = Get-DS $e
    Assert-True $s.Ok 'ok'; Assert-Equal 2 @($s.Commits).Count 'commits'
    Assert-Equal 'second' $s.Commits[0].Subject 'subject'; Assert-Equal 'body line' $s.Commits[0].Body 'body'; Assert-Equal 'T' $s.Commits[0].Author 'author'
    Assert-Equal 2 @($s.Files).Count 'files'; Assert-Equal 2 @($s.Diffs).Count 'diffs'
    Assert-True ($s.DiffDir -ceq $e.Out) 'outdir'
    Assert-True (-not $e.Out.StartsWith($e.Repo)) 'outside repo'
}
Test-Case 'delivery: single file stays an array in JSON' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'first'
    $j = ConvertTo-Json -InputObject (Get-DS $e) -Depth 8
    $o = $j | ConvertFrom-Json
    Assert-True ($j -match '"Commits":\s*\[') 'commits array'; Assert-True ($j -match '"Files":\s*\[') 'files array'; Assert-Equal 'f1.txt' $o.Files[0] 'file'
}
Test-Case 'delivery: merge of already-pushed main adds only own commits and own diff' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    $o = Join-Path $e.B 'other'; Invoke-G $e.B @('clone', '-q', (Join-Path $e.B 'remote.git'), $o)
    Add-Commit $o 'm1.txt' 'main' 'm1'; Invoke-G $o @('push', '-q', 'origin', 'main')
    Invoke-G $e.Repo @('fetch', '-q'); Invoke-G $e.Repo @('merge', '-q', '--no-edit', 'origin/main'); Add-Commit $e.Repo 'f3.txt' 'three' 'f3'
    $s = Get-DS $e
    Assert-Equal 'f3,f1' (($s.Commits | ForEach-Object { $_.Subject }) -join ',') 'own commits only'
    Assert-Equal 'f1.txt,f3.txt' ((@($s.Files) | Sort-Object) -join ',') 'own files only'
}
Test-Case 'delivery: fetch picks up commits pushed meanwhile (no false positive)' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    $o = Join-Path $e.B 'other'; Invoke-G $e.B @('clone', '-q', (Join-Path $e.B 'remote.git'), $o)
    Invoke-G $o @('checkout', '-q', '-b', 'feat2'); Add-Commit $o 'x.txt' 'x' 'x1'; Invoke-G $o @('push', '-q', 'origin', 'feat2')
    Invoke-G $e.Repo @('merge', '-q', '--no-edit', 'main')
    $s = Get-DS $e
    Assert-Equal 'f1' (($s.Commits | ForEach-Object { $_.Subject }) -join ',') 'commits'
}
Test-Case 'delivery: nothing to deliver' {
    $e = New-DeliveryEnv; $s = Get-DS $e
    Assert-True (-not $s.Ok) 'not ok'; Assert-Equal 'nothing to deliver' ($s.Problems -join '|') 'problem'
}
Test-Case 'delivery: no remote needs a base; explicit base gives commits from it' {
    $e = New-DeliveryEnv $false; Add-Commit $e.Repo 'b.txt' 'b' 'c2'; Add-Commit $e.Repo 'c.txt' 'c' 'c3'
    $s = Get-DS $e
    Assert-True (-not $s.Ok) 'not ok'; Assert-Equal 'no remote: base required' ($s.Problems -join '|') 'problem'
    $s = Get-DS $e 'HEAD~2'
    Assert-True $s.Ok 'ok with base'; Assert-Equal 'c3,c2' (($s.Commits | ForEach-Object { $_.Subject }) -join ',') 'commits'
    Assert-Equal 'b.txt,c.txt' ((@($s.Files) | Sort-Object) -join ',') 'files'
    Assert-Equal @(& git -C $e.Repo rev-parse HEAD~2)[0] $s.Base 'base sha'
}
Test-Case 'delivery: unreachable remote gives a warning and goes on' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    Invoke-G $e.Repo @('remote', 'set-url', 'origin', (Join-Path $e.B 'gone.git'))
    $s = Get-DS $e
    Assert-True $s.Ok 'ok'; Assert-Equal 'git fetch failed: working with local state' ($s.Warnings -join '|') 'warning'
}
Test-Case 'delivery: names with space and non-ASCII get a safe diff file' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    $n = 'sub dir/' + [char]0xE8 + ' file.txt'; Add-Commit $e.Repo $n 'hello' 'accent'
    $s = Get-DS $e
    Assert-Equal $n $s.Files[0] 'file name'
    $d = $s.Diffs[0]; Assert-Equal $n $d.Path 'diff path'
    Assert-True ($d.File -cmatch '^[A-Za-z0-9._-]+\.diff$') 'safe name'
    Assert-True ([IO.File]::ReadAllText((Join-Path $s.DiffDir $d.File)) -like '*+hello*') 'diff content'
}
Test-Case 'delivery: lock files, vendor, binaries excluded; big files skipped with reason' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    $p = Join-Path $e.Repo 'x'; New-Item -ItemType Directory -Force -Path (Join-Path $e.Repo 'vendor/pkg') | Out-Null
    [IO.File]::WriteAllText((Join-Path $e.Repo 'composer.lock'), "{}`n")
    [IO.File]::WriteAllText((Join-Path $e.Repo 'sub-package-lock.json'), "{}`n")
    [IO.File]::WriteAllText((Join-Path $e.Repo 'vendor/pkg/a.php'), "<?php`n")
    [IO.File]::WriteAllBytes((Join-Path $e.Repo 'img.bin'), [byte[]](0, 1, 2, 0, 255, 0, 7))
    [IO.File]::WriteAllText((Join-Path $e.Repo 'big.txt'), ((1..2500 | ForEach-Object { "line $_" }) -join "`n"))
    [IO.File]::WriteAllText((Join-Path $e.Repo 'small.txt'), "s`n")
    Invoke-G $e.Repo @('add', '-A'); Invoke-G $e.Repo @('commit', '-q', '-m', 'mix')
    $s = Get-DS $e
    Assert-Equal 'small.txt,sub-package-lock.json' ((@($s.Diffs) | ForEach-Object { $_.Path } | Sort-Object) -join ',') 'only non-excluded files have a diff'
    Assert-Equal 2 @(Get-ChildItem $s.DiffDir -Filter '*.diff').Count 'one diff file'
    Assert-Equal 6 @($s.Files).Count 'all listed in Files'
    $r = @{}; foreach ($k in $s.Skipped) { $r[$k.Path] = $k.Reason }
    Assert-Equal 'lock file' $r['composer.lock'] 'lock'; Assert-Equal 'excluded folder' $r['vendor/pkg/a.php'] 'vendor'
    Assert-Equal 'binary' $r['img.bin'] 'binary'; Assert-Equal 'diff too large: 2500 lines' $r['big.txt'] 'big'
    Assert-True (-not $r.ContainsKey('sub-package-lock.json')) 'similar name is not a lock'
}
Test-Case 'delivery: problems detached, dirty, merge in progress, not a root' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    [IO.File]::WriteAllText((Join-Path $e.Repo 'dirty.txt'), 'x')
    Assert-Equal 'working tree not clean' ((Get-DS $e).Problems -join '|') 'dirty'
    Remove-Item (Join-Path $e.Repo 'dirty.txt')
    [IO.File]::WriteAllText((Join-Path $e.Repo '.git/MERGE_HEAD'), (@(& git -C $e.Repo rev-parse HEAD)[0] + "`n"))
    Assert-True (@((Get-DS $e).Problems) -contains 'rebase or merge in progress') 'merge'
    Remove-Item (Join-Path $e.Repo '.git/MERGE_HEAD')
    Invoke-G $e.Repo @('checkout', '-q', '--detach')
    Assert-Equal 'detached HEAD' ((Get-DS $e).Problems -join '|') 'detached'
    $sub = Join-Path $e.Repo 'app'; New-Item -ItemType Directory -Path $sub | Out-Null
    $e2 = [pscustomobject]@{ Repo = $sub; Home = $e.Home; Out = $e.Out }
    Write-EnesiProfile $sub ([pscustomobject]@{ schema = 1; stack = 'laravel'; root_app = '.'; verify = [pscustomobject]@{}; onboarded_with = 'x' }) | Out-Null
    Save-ProfileApproval $sub $e.Home
    Assert-Equal 'not a git repository root' ((Get-DS $e2).Problems -join '|') 'subfolder'
}
}

Test-Case 'delivery: profile missing, invalid, not approved (no git needed)' {
    $b = Join-Path ([IO.Path]::GetTempPath()) ("enesi dp " + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $b | Out-Null; $h = Join-Path $b 'home'
    Assert-Equal 'profile missing or invalid' ((Get-DeliveryState $b $script:Boom '' '' $h).Problems -join '|') 'missing'
    New-Item -ItemType Directory -Path (Join-Path $b '.enesi') | Out-Null
    [IO.File]::WriteAllText((Join-Path $b '.enesi/progetto.json'), '{"schema":2}')
    Assert-Equal 'profile missing or invalid' ((Get-DeliveryState $b $script:Boom '' '' $h).Problems -join '|') 'invalid'
    Remove-Item (Join-Path $b '.enesi/progetto.json')
    Write-EnesiProfile $b ([pscustomobject]@{ schema = 1; stack = 'laravel'; root_app = '.'; verify = [pscustomobject]@{}; onboarded_with = 'x' }) | Out-Null
    $s = Get-DeliveryState $b $script:Boom '' '' $h
    Assert-True (-not $s.Ok) 'not ok'; Assert-Equal 'profile not approved on this machine' ($s.Problems -join '|') 'unapproved'
    Assert-Equal 0 @($s.Commits).Count 'no commits'
}
Test-Case 'delivery: not a git repository root when git is missing' {
    $b = Join-Path ([IO.Path]::GetTempPath()) ("enesi dn " + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $b | Out-Null; $h = Join-Path $b 'home'
    Write-EnesiProfile $b ([pscustomobject]@{ schema = 1; stack = 'laravel'; root_app = '.'; verify = [pscustomobject]@{}; onboarded_with = 'x' }) | Out-Null
    Save-ProfileApproval $b $h
    $nogit = { param($f, $a, $w, $t) [pscustomobject]@{ Found = $false; TimedOut = $false; ExitCode = -1; Stdout = ''; Stderr = '' } }
    Assert-Equal 'not a git repository root' ((Get-DeliveryState $b $nogit '' '' $h).Problems -join '|') 'nogit'
}
Test-Case 'delivery: check.ps1 -Mode Delivery prints JSON, exit 1 when not ok, never reads stdin' {
    $b = Join-Path ([IO.Path]::GetTempPath()) ("enesi dc " + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $b | Out-Null
    $old = $env:CLAUDE_PROJECT_DIR; $env:CLAUDE_PROJECT_DIR = $b
    try { $r = Invoke-External (Get-Process -Id $PID).Path @('-NoProfile', '-File', (Join-Path $root 'scripts/check.ps1'), '-Mode', 'Delivery') '' 60 }
    finally { $env:CLAUDE_PROJECT_DIR = $old }
    Assert-Equal 1 $r.ExitCode 'exit'
    $o = $r.Stdout | ConvertFrom-Json
    Assert-Equal 'profile missing or invalid' ($o.Problems -join '|') 'problem'; Assert-Equal $false $o.Ok 'Ok'
}
