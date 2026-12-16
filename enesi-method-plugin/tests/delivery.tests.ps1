# Delivery state: real temporary git repositories with a local bare remote.
$script:HasGit = [bool](Get-Command git -CommandType Application -ErrorAction SilentlyContinue)
if (-not $script:HasGit) { Write-Host 'SKIP git not found (delivery tests)' }

$script:DlTemp = @()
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
function New-DeliveryEnv([bool]$remote = $true, $tracker = $null, [string]$plansDir = '') {
    $b = Join-Path ([IO.Path]::GetTempPath()) ("enesi dl " + [guid]::NewGuid().ToString('N'))
    $repo = Join-Path $b 'repo'; New-Item -ItemType Directory -Path $repo | Out-Null
    Invoke-G $repo @('init', '-q')
    $pf = [pscustomobject]@{ schema = 1; stack = 'laravel'; root_app = '.'; verify = [pscustomobject]@{}; onboarded_with = 'enesi-method 0.2.0' }
    if ($null -ne $tracker) { $pf | Add-Member -NotePropertyName tracker -NotePropertyValue $tracker }
    if ($plansDir) { $pf | Add-Member -NotePropertyName plans_dir -NotePropertyValue $plansDir }
    Write-EnesiProfile $repo $pf | Out-Null
    Add-Commit $repo 'a.txt' 'a' 'init'
    if ($remote) {
        $bare = Join-Path $b 'remote.git'
        Invoke-G $b @('init', '-q', '--bare', $bare)
        Invoke-G $repo @('remote', 'add', 'origin', $bare); Invoke-G $repo @('push', '-q', '-u', 'origin', 'main')
    }
    $h = Join-Path $b 'home'; Save-ProfileApproval $repo $h
    $script:DlTemp += $b
    [pscustomobject]@{ B = $b; Repo = $repo; Home = $h; Out = (Join-Path $b 'out') }
}
function Add-PushedPlan($e, [string]$name, [string]$ticket) {
    Add-Commit $e.Repo "docs/piani/$name" "Ticket: $ticket`n`nplan" "plan $name"; Invoke-G $e.Repo @('push', '-q', 'origin', 'main')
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
Test-Case 'delivery: plan added in delivered commits is reported' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    Add-Commit $e.Repo 'docs/piani/2026-12-16-somma.md' 'plan' 'plan'; Add-Commit $e.Repo 'app/x.php' 'x' 'code'
    $s = Get-DS $e
    Assert-Equal 'docs/piani/2026-12-16-somma.md' (@($s.Plans) -join '|') 'plans'
    Assert-True (@($s.Warnings) -cnotcontains 'no plan found') 'no warning'
}
Test-Case 'delivery: no plan gives a warning; early return has empty Plans' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    $s = Get-DS $e; Assert-Equal 0 @($s.Plans).Count 'none'; Assert-True (@($s.Warnings) -ccontains 'no plan found') 'warning'
    $s2 = Get-DS (New-DeliveryEnv); Assert-Equal 0 @($s2.Plans).Count 'early'; Assert-True (@($s2.Warnings) -cnotcontains 'no plan found') 'no warning on early return'
}
Test-Case 'delivery: plan name with spaces and accents' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    $n = 'docs/piani/2026-12-16-modifica ' + [char]0xE8 + '.md'
    Add-Commit $e.Repo $n 'plan' 'plan'
    $s = Get-DS $e
    Assert-Equal 1 @($s.Plans).Count 'one'; Assert-True ($s.Plans[0] -ceq $n) 'identical'
}
Test-Case 'delivery: plan already pushed is found by ticket key' {
    $e = New-DeliveryEnv $true ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' })
    Add-PushedPlan $e '2026-12-01-a.md' 'PROJ-7'
    Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'PROJ-7 somma'
    $s = Get-DS $e
    Assert-Equal 'docs/piani/2026-12-01-a.md' (@($s.Plans) -join '|') 'found'
    $e = New-DeliveryEnv $true ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' })
    Add-PushedPlan $e '2026-12-01-a.md' 'PROJ-12'
    Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'PROJ-1 x'
    $s = Get-DS $e
    Assert-Equal 0 @($s.Plans).Count 'other ticket'; Assert-True (@($s.Warnings) -ccontains 'no plan found') 'warning'
}
Test-Case 'delivery: plan found by ticket for github, trello and deck' {
    $cases = @(
        @([pscustomobject]@{ type = 'github'; ref = 'a/b' }, '#5', 'fix #5'),
        @([pscustomobject]@{ type = 'trello'; ref = 'board' }, 'https://trello.com/c/AbC123', 'see https://trello.com/c/AbC123'),
        @([pscustomobject]@{ type = 'deck'; ref = 'https://cloud.example.com' }, 'https://cloud.example.com/apps/deck/card/42', 'card https://cloud.example.com/apps/deck/card/42'))
    foreach ($c in $cases) {
        $e = New-DeliveryEnv $true $c[0]; Add-PushedPlan $e '2026-12-01-a.md' $c[1]
        Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' $c[2]
        $s = Get-DS $e
        Assert-Equal 'docs/piani/2026-12-01-a.md' (@($s.Plans) -join '|') $c[0].type
    }
}
Test-Case 'delivery: plan in commits and plan by ticket are both reported' {
    $e = New-DeliveryEnv $true ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' })
    Add-PushedPlan $e '2026-12-01-old.md' 'PROJ-7'
    Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'docs/piani/2026-12-16-new.md' 'plan' 'PROJ-7 plan'
    $s = Get-DS $e
    Assert-Equal 'docs/piani/2026-12-16-new.md|docs/piani/2026-12-01-old.md' (@($s.Plans) -join '|') 'both, newest first'
}
Test-Case 'delivery: deleted plan and linked plans are ignored' {
    $e = New-DeliveryEnv $true ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' })
    Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    Add-Commit $e.Repo 'docs/piani/keep.txt' 'x' 'keep'; Add-Commit $e.Repo 'docs/piani/gone.md' 'plan' 'plan'; Invoke-G $e.Repo @('rm', '-q', 'docs/piani/gone.md'); Invoke-G $e.Repo @('commit', '-q', '-m', 'PROJ-7 rm')
    $s = Get-DS $e; Assert-Equal 0 @($s.Plans).Count 'deleted'
    $out = Join-Path $e.B 'outside.md'; [IO.File]::WriteAllText($out, "Ticket: PROJ-7`n")
    $ok = $true; try { New-Item -ItemType SymbolicLink -Path (Join-Path $e.Repo 'docs/piani/l.md') -Target $out -ErrorAction Stop | Out-Null } catch { $ok = $false }
    if (-not $ok) { Write-Host 'SKIP symlink not creatable'; return }
    Invoke-G $e.Repo @('add', '-A'); Invoke-G $e.Repo @('commit', '-q', '-m', 'PROJ-7 link')
    $s = Get-DS $e; Assert-Equal 0 @($s.Plans).Count 'link'
}
Test-Case 'delivery: docs/piani as a link gives no plans' {
    $e = New-DeliveryEnv $true ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' })
    Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    $out = Join-Path $e.B 'outdocs'; New-Item -ItemType Directory -Path $out | Out-Null
    [IO.File]::WriteAllText((Join-Path $out '2026-12-01-p.md'), "Ticket: PROJ-7`n")
    New-Item -ItemType Directory -Path (Join-Path $e.Repo 'docs') | Out-Null
    $ok = $true; try { New-Item -ItemType SymbolicLink -Path (Join-Path $e.Repo 'docs/piani') -Target $out -ErrorAction Stop | Out-Null } catch { $ok = $false }
    if (-not $ok) { Write-Host 'SKIP symlink not creatable'; return }
    Invoke-G $e.Repo @('add', '-A'); Invoke-G $e.Repo @('commit', '-q', '-m', 'PROJ-7 link')
    $s = Get-DS $e; Assert-Equal 0 @($s.Plans).Count 'linked dir'
}
Test-Case 'delivery: docs as a link gives no plans' {
    $e = New-DeliveryEnv $true ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' })
    Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    $out = Join-Path $e.B 'outdocs'; New-Item -ItemType Directory -Path (Join-Path $out 'piani') | Out-Null
    [IO.File]::WriteAllText((Join-Path $out 'piani/2026-12-01-p.md'), "Ticket: PROJ-7`n")
    $ok = $true; try { New-Item -ItemType SymbolicLink -Path (Join-Path $e.Repo 'docs') -Target $out -ErrorAction Stop | Out-Null } catch { $ok = $false }
    if (-not $ok) { Write-Host 'SKIP symlink not creatable'; return }
    Invoke-G $e.Repo @('add', '-A'); Invoke-G $e.Repo @('commit', '-q', '-m', 'PROJ-7 link')
    $s = Get-DS $e; Assert-Equal 0 @($s.Plans).Count 'linked docs'
}
Test-Case 'delivery: plan renamed out of docs/piani/ is not found' {
    $e = New-DeliveryEnv $true ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' })
    Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    Add-Commit $e.Repo 'docs/piani/a.md' "Ticket: PROJ-7`n`nplan" 'plan'
    New-Item -ItemType Directory -Path (Join-Path $e.Repo 'other') | Out-Null
    Invoke-G $e.Repo @('mv', 'docs/piani/a.md', 'other/a.md'); Invoke-G $e.Repo @('commit', '-q', '-m', 'PROJ-7 move')
    $s = Get-DS $e; Assert-Equal 0 @($s.Plans).Count 'renamed out'
}
Test-Case 'delivery: plans_dir from the profile (commits and ticket), docs/piani ignored' {
    $e = New-DeliveryEnv $true ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' }) 'private/docs/piani'
    Add-Commit $e.Repo 'private/docs/piani/2026-12-01-a.md' "Ticket: PROJ-7`n`nplan" 'plan a'; Invoke-G $e.Repo @('push', '-q', 'origin', 'main')
    Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    Add-Commit $e.Repo 'private/docs/piani/2026-12-16-b.md' 'plan' 'plan b'; Add-Commit $e.Repo 'docs/piani/2026-12-17-c.md' "Ticket: PROJ-7`n" 'PROJ-7 c'
    $s = Get-DS $e
    Assert-Equal 'private/docs/piani/2026-12-16-b.md|private/docs/piani/2026-12-01-a.md' (@($s.Plans) -join '|') 'plans_dir only'
}
Test-Case 'delivery: a link on an intermediate segment of plans_dir gives no plans' {
    $e = New-DeliveryEnv $true ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' }) 'private/docs/piani'
    Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    $out = Join-Path $e.B 'outdocs'; New-Item -ItemType Directory -Path (Join-Path $out 'piani') | Out-Null
    [IO.File]::WriteAllText((Join-Path $out 'piani/2026-12-01-p.md'), "Ticket: PROJ-7`n")
    New-Item -ItemType Directory -Path (Join-Path $e.Repo 'private') | Out-Null
    $ok = $true; try { New-Item -ItemType SymbolicLink -Path (Join-Path $e.Repo 'private/docs') -Target $out -ErrorAction Stop | Out-Null } catch { $ok = $false }
    if (-not $ok) { Write-Host 'SKIP symlink not creatable'; return }
    Invoke-G $e.Repo @('add', '-A'); Invoke-G $e.Repo @('commit', '-q', '-m', 'PROJ-7 link')
    $s = Get-DS $e; Assert-Equal 0 @($s.Plans).Count 'linked segment'
}
Test-Case 'delivery: at most 3 plans, newest first' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    foreach ($d in '2026-12-02', '2026-12-04', '2026-12-01', '2026-12-03') { Add-Commit $e.Repo "docs/piani/$d-p.md" 'plan' "plan $d" }
    $s = Get-DS $e
    Assert-Equal 'docs/piani/2026-12-04-p.md|docs/piani/2026-12-03-p.md|docs/piani/2026-12-02-p.md' (@($s.Plans) -join '|') 'top 3'
}
Test-Case 'delivery: compact JSON keeps Plans as array' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'docs/piani/2026-12-16-p.md' 'plan' 'plan'
    $j = ConvertTo-Json -InputObject (Get-DeliveryCompact (Get-DS $e) @()) -Depth 8
    Assert-True ($j -match '"Plans":\s*\[') 'plans array'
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
Test-Case 'delivery: fetch refreshes remote refs (no false positive from a stale tracking ref)' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    $old = @(& git -C $e.Repo rev-parse origin/main)[0]
    $o = Join-Path $e.B 'other'; Invoke-G $e.B @('clone', '-q', (Join-Path $e.B 'remote.git'), $o)
    Add-Commit $o 'm2.txt' 'm2' 'm2'; Invoke-G $o @('push', '-q', 'origin', 'main')
    Invoke-G $e.Repo @('fetch', '-q'); Invoke-G $e.Repo @('merge', '-q', '--no-edit', 'origin/main')
    Invoke-G $e.Repo @('update-ref', 'refs/remotes/origin/main', $old)   # stale again
    $s = Get-DS $e
    Assert-Equal 'f1' (($s.Commits | ForEach-Object { $_.Subject }) -join ',') 'm2 not listed'
    Assert-Equal 'f1.txt' ($s.Files -join ',') 'own files only'
}
Test-Case 'delivery: -Base with a remote present uses it; invalid and dash-prefixed bases throw' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'; Add-Commit $e.Repo 'f2.txt' 'two' 'f2'
    $s = Get-DS $e 'HEAD~1'
    Assert-Equal 'f2' (($s.Commits | ForEach-Object { $_.Subject }) -join ',') 'from base'
    Assert-Equal 'f2.txt' ($s.Files -join ',') 'files'
    $t = $false; try { $null = Get-DS $e 'nope-ref' } catch { $t = $true }; Assert-True $t 'invalid base throws'
    $t = $false; try { $null = Get-DS $e '--output=x' } catch { $t = $true }; Assert-True $t 'dash base throws'
    Assert-True (-not (Test-Path (Join-Path $e.Repo 'x'))) 'nothing written'
}
Test-Case 'delivery: a failing git call throws instead of reading as clean' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    $bad = { param($f, $a, $w, $t) if ($a -contains 'status') { return [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 128; Stdout = ''; Stderr = 'boom' } }; Invoke-External $f $a $w $t }
    $t = $false; try { $null = Get-DeliveryState $e.Repo $bad $e.Out '' $e.Home } catch { $t = $true }
    Assert-True $t 'throws'
}
Test-Case 'delivery: fetch keeps the developer ssh command' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    Invoke-G $e.Repo @('config', 'core.sshCommand', 'ssh -i /dev/null')
    $seen = New-Object System.Collections.Generic.List[object]
    $cap = { param($f, $a, $w, $t, $v) $seen.Add([pscustomobject]@{ A = ($a -join ' '); V = $v }); Invoke-External $f $a $w $t $v }.GetNewClosure()
    $null = Get-DeliveryState $e.Repo $cap $e.Out '' $e.Home
    $fe = @($seen | Where-Object { $_.A -like '* fetch *' })
    Assert-Equal '0' $fe[0].V['GIT_TERMINAL_PROMPT'] 'prompt off'; Assert-True (-not $fe[0].V.ContainsKey('GIT_SSH_COMMAND')) 'no override'
}
Test-Case 'delivery: fetch runs with a no-prompt environment, other calls without' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    $seen = New-Object System.Collections.Generic.List[object]
    $cap = { param($f, $a, $w, $t, $v) $seen.Add([pscustomobject]@{ A = ($a -join ' '); V = $v }); Invoke-External $f $a $w $t $v }.GetNewClosure()
    # Isolate from the machine's own ssh setup (env and global/system git config).
    $saved = @{}; foreach ($n in 'GIT_SSH', 'GIT_SSH_COMMAND', 'GIT_CONFIG_GLOBAL', 'GIT_CONFIG_NOSYSTEM') { $saved[$n] = [Environment]::GetEnvironmentVariable($n) }
    $empty = Join-Path ([IO.Path]::GetTempPath()) ('enesi-empty-' + [guid]::NewGuid().ToString('N') + '.gitconfig'); [IO.File]::WriteAllText($empty, '')
    try {
        [Environment]::SetEnvironmentVariable('GIT_SSH', $null); [Environment]::SetEnvironmentVariable('GIT_SSH_COMMAND', $null)
        [Environment]::SetEnvironmentVariable('GIT_CONFIG_GLOBAL', $empty); [Environment]::SetEnvironmentVariable('GIT_CONFIG_NOSYSTEM', '1')
        $s = Get-DeliveryState $e.Repo $cap $e.Out '' $e.Home
    } finally { foreach ($n in $saved.Keys) { [Environment]::SetEnvironmentVariable($n, $saved[$n]) }; Remove-Item -LiteralPath $empty -ErrorAction SilentlyContinue }
    Assert-True $s.Ok 'ok'
    $fe = @($seen | Where-Object { $_.A -like '* fetch *' })
    Assert-Equal 1 $fe.Count 'one fetch'
    Assert-Equal '0' $fe[0].V['GIT_TERMINAL_PROMPT'] 'prompt off'; Assert-Equal 'ssh -o BatchMode=yes' $fe[0].V['GIT_SSH_COMMAND'] 'ssh batch'
    Assert-Equal 0 @($seen | Where-Object { $_.A -notlike '* fetch *' -and $_.V -and $_.V.ContainsKey('GIT_SSH_COMMAND') }).Count 'others'
}
Test-Case 'delivery: git errors other than "not a repository" throw with the git message' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    foreach ($c in @(@('--show-cdup', 'detected dubious ownership'), @('symbolic-ref', 'symref boom'), @('HEAD', 'head boom'))) {
        $key = $c[0]; $msg = $c[1]
        $bad = { param($f, $a, $w, $t, $v) if ($a -contains $key -and ($key -ne 'HEAD' -or $a -contains '--verify')) { return [pscustomobject]@{ Found = $true; TimedOut = $false; ExitCode = 128; Stdout = ''; Stderr = "fatal: $msg`nsecond line" } }; Invoke-External $f $a $w $t $v }.GetNewClosure()
        $m = ''; try { $null = Get-DeliveryState $e.Repo $bad $e.Out '' $e.Home } catch { $m = $_.Exception.Message }
        Assert-True ($m -like "*$msg*" -and $m -notlike '*second line*') "$key [$m]"
    }
}
Test-Case 'delivery: a plain folder is not a git repository root' {
    $b = Join-Path ([IO.Path]::GetTempPath()) ("enesi dr " + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $b | Out-Null
    $script:DlTemp += $b; $h = Join-Path $b 'home'
    Write-EnesiProfile $b ([pscustomobject]@{ schema = 1; stack = 'laravel'; root_app = '.'; verify = [pscustomobject]@{}; onboarded_with = 'x' }) | Out-Null
    Save-ProfileApproval $b $h
    Assert-Equal 'not a git repository root' ((Get-DeliveryState $b $null '' '' $h).Problems -join '|') 'plain folder'
}
Test-Case 'delivery: commits with no net change give a warning' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'add'
    Invoke-G $e.Repo @('rm', '-q', 'f1.txt'); Invoke-G $e.Repo @('commit', '-q', '-m', 'remove')
    $s = Get-DS $e
    Assert-True $s.Ok 'ok'; Assert-Equal 2 @($s.Commits).Count 'commits'; Assert-Equal 0 @($s.Files).Count 'files'
    Assert-Equal 'no net changes' (($s.Warnings | Where-Object { $_ -cne 'no plan found' }) -join '|') 'warning'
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
    Assert-True $s.Ok 'ok'; Assert-Equal 'git fetch failed: working with local state' (($s.Warnings | Where-Object { $_ -cne 'no plan found' }) -join '|') 'warning'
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
Test-Case 'delivery: git not found when git is missing' {
    $b = Join-Path ([IO.Path]::GetTempPath()) ("enesi dn " + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $b | Out-Null; $h = Join-Path $b 'home'
    Write-EnesiProfile $b ([pscustomobject]@{ schema = 1; stack = 'laravel'; root_app = '.'; verify = [pscustomobject]@{}; onboarded_with = 'x' }) | Out-Null
    Save-ProfileApproval $b $h
    $nogit = { param($f, $a, $w, $t) [pscustomobject]@{ Found = $false; TimedOut = $false; ExitCode = -1; Stdout = ''; Stderr = '' } }
    Assert-Equal 'git not found' ((Get-DeliveryState $b $nogit '' '' $h).Problems -join '|') 'nogit'
}
if ($script:HasGit) {
Test-Case 'delivery: check.ps1 -Mode Delivery happy path prints JSON and exits 0' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    $old = @($env:CLAUDE_PROJECT_DIR, $env:CLAUDE_CONFIG_DIR); $env:CLAUDE_PROJECT_DIR = $e.Repo; $env:CLAUDE_CONFIG_DIR = $e.Home
    try { $r = Invoke-External (Get-Process -Id $PID).Path @('-NoProfile', '-File', (Join-Path $root 'scripts/check.ps1'), '-Mode', 'Delivery') '' 120 }
    finally { $env:CLAUDE_PROJECT_DIR = $old[0]; $env:CLAUDE_CONFIG_DIR = $old[1] }
    Assert-Equal 0 $r.ExitCode "exit ($($r.Stderr))"
    $o = $r.Stdout | ConvertFrom-Json
    Assert-Equal $true $o.Ok 'Ok'; Assert-Equal 'f1' $o.Subjects[0] 'commit'; Assert-Equal 1 $o.Counts.Files 'file count'
    Assert-True ((Split-Path -Leaf $o.DiffDir) -like 'enesi-consegna-*') 'default dir name'
    $t = Join-Path $e.Repo '.enesi/tmp'
    Assert-Equal ([IO.Path]::GetFullPath($t)) ([IO.Path]::GetFullPath((Split-Path -Parent $o.DiffDir))) 'dir inside <root>/.enesi/tmp'
    Assert-Equal "*`n" ([IO.File]::ReadAllText((Join-Path $t '.gitignore'))) 'gitignore'
    foreach ($n in $o.Written) { Assert-True (Test-Path (Join-Path $o.DiffDir $n)) "written $n" }
    Assert-Equal '' ((& git -C $e.Repo status --porcelain) -join '|') 'git status clean with the delivery dir present'
    $s2 = Get-DeliveryState $e.Repo $null '' '' $e.Home
    Assert-True $s2.Ok "second run still clean [$($s2.Problems -join '|')]"
    Assert-True (Remove-DeliveryDir $o.DiffDir $e.Repo) 'cleanup accepted'; $null = Remove-DeliveryDir $s2.DiffDir $e.Repo
    Assert-True (-not (Test-Path $o.DiffDir)) 'removed'
}
Test-Case 'delivery: refused when .enesi/tmp or its .gitignore is a link; nothing written outside' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f1.txt' 'one' 'f1'
    [IO.File]::AppendAllText((Join-Path $e.Repo '.git/info/exclude'), "`n.enesi/tmp`n")   # stands in for a committed link
    $out = Join-Path $e.B 'outside'; New-Item -ItemType Directory -Path $out | Out-Null
    $ok = $true; try { New-Item -ItemType SymbolicLink -Path (Join-Path $e.Repo '.enesi/tmp') -Target $out -ErrorAction Stop | Out-Null } catch { $ok = $false }
    if (-not $ok) { Write-Host 'SKIP symlink not creatable'; return }
    $m1 = ''; try { $null = Get-DeliveryState $e.Repo $null '' '' $e.Home } catch { $m1 = $_.Exception.Message }
    $n1 = @(Get-ChildItem -LiteralPath $out -Force).Count
    (Get-Item -LiteralPath (Join-Path $e.Repo '.enesi/tmp') -Force).Delete()
    $t = Join-Path $e.Repo '.enesi/tmp'; New-Item -ItemType Directory -Path $t | Out-Null
    $victim = Join-Path $out 'victim.txt'; [IO.File]::WriteAllText($victim, 'keep')
    New-Item -ItemType SymbolicLink -Path (Join-Path $t '.gitignore') -Target $victim | Out-Null
    $m2 = ''; try { $null = Get-DeliveryState $e.Repo $null '' '' $e.Home } catch { $m2 = $_.Exception.Message }
    $n2 = @(Get-ChildItem -LiteralPath $t -Force).Count
    (Get-Item -LiteralPath (Join-Path $t '.gitignore') -Force).Delete()
    Assert-True ($m1 -like '*link*') "tmp link refused [$m1]"; Assert-Equal 0 $n1 'nothing written through the link'
    Assert-True ($m2 -like '*link*') "gitignore link refused [$m2]"; Assert-Equal 'keep' ([IO.File]::ReadAllText($victim)) 'target untouched'
    Assert-Equal 1 $n2 'no delivery dir created'
}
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

foreach ($t in $script:DlTemp) { Remove-Item -LiteralPath $t -Recurse -Force -ErrorAction SilentlyContinue }
