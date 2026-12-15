# Ticket keys found in commit text (untrusted: regex only).
function New-Tr([string]$type, [string]$ref) { [pscustomobject]@{ type = $type; ref = $ref } }
function New-Cm([string]$s, [string]$b = '') { [pscustomobject]@{ Id = 'x'; Author = 'T'; Subject = $s; Body = $b } }
function Join-Keys($t, $c) { (@(Get-TicketKeys $t $c) -join ',') }
function Assert-Keys($t, $c, [int]$n, [string]$label) {
    $k = [string[]]@(Get-TicketKeys $t $c)   # the callers' contract
    Assert-Equal $n $k.Count "$label : count"; if ($n -gt 0) { Assert-Equal 'String' $k[0].GetType().Name "$label : element" }
}

Test-Case 'tickets: jira finds PROJ-12, ignores other prefixes and PROJ- without number' {
    Assert-Equal 'PROJ-12,PROJ-7' (Join-Keys (New-Tr 'jira' 'PROJ') @((New-Cm 'fix PROJ-12 and ABC-3', 'see PROJ- and proj-9 and XPROJ-5 and PROJ-7.'))) 'jira'
}
Test-Case 'tickets: jira ref is escaped' {
    Assert-Equal '' (Join-Keys (New-Tr 'jira' 'P.J') @((New-Cm 'PXJ-1'))) 'escaped'
}
Test-Case 'tickets: github finds #5 and o/r#7, ignores x/y#8, urls and words' {
    $c = @((New-Cm 'closes #5, o/r#7' 'x/y#8 http://a.example/b#9 &#123; abc#4 #5 again'))
    Assert-Equal '#5,#7' (Join-Keys (New-Tr 'github' 'o/r') $c) 'github'
}
Test-Case 'tickets: trello card link' {
    Assert-Equal 'AbCd1234' (Join-Keys (New-Tr 'trello' 'board1') @((New-Cm 'see' 'https://trello.com/c/AbCd1234/12-title'))) 'trello'
}
Test-Case 'tickets: deck card links under the configured base only' {
    $c = @((New-Cm 'a' "https://cloud.example.it/index.php/apps/deck/#/board/1/card/42`nhttps://cloud.example.it/apps/deck/board/1/card/43`nhttps://other.example.it/apps/deck/board/1/card/44"))
    Assert-Equal '42,43' (Join-Keys (New-Tr 'deck' 'https://cloud.example.it/') $c) 'deck'
}
Test-Case 'tickets: null tracker gives nothing; duplicates removed, order kept' {
    Assert-Equal '' (Join-Keys $null @((New-Cm 'PROJ-1'))) 'null'
    Assert-Equal 'PROJ-2,PROJ-1' (Join-Keys (New-Tr 'jira' 'PROJ') @((New-Cm 'PROJ-2 PROJ-1'), (New-Cm 'PROJ-2'))) 'distinct'
}
Test-Case 'tickets: counts and array type for 0, 1 and 2 keys (no git needed)' {
    $j = New-Tr 'jira' 'PROJ'
    Assert-Keys $j @((New-Cm 'nothing')) 0 'zero'; Assert-Keys $null @() 0 'null tracker'; Assert-Keys $j @() 0 'no commits'
    Assert-Keys $j @((New-Cm 'PROJ-1')) 1 'one'; Assert-Keys $j @((New-Cm 'PROJ-1 PROJ-2')) 2 'two'
}
Test-Case 'tickets: digit in project key, Body null, github forms' {
    Assert-Equal 'AB2-5' (Join-Keys (New-Tr 'jira' 'AB2') @((New-Cm 'AB2-5' $null))) 'AB2'
    $g = New-Tr 'github' 'o/r'
    Assert-Equal '#5' (Join-Keys $g @((New-Cm 'Fixes #5'))) 'Fixes #5'
    Assert-Equal '#12' (Join-Keys $g @((New-Cm 'feat: x (#12)'))) '(#12)'
    Assert-Keys $g @((New-Cm 'Fixes #5')) 1 'one github'
}
Test-Case 'tickets: trello host boundary, deck short card link' {
    Assert-Equal '' (Join-Keys (New-Tr 'trello' 'b') @((New-Cm 'https://faketrello.com/c/AbCd1234/x'))) 'faketrello'
    Assert-Equal 'AbCd1234' (Join-Keys (New-Tr 'trello' 'b') @((New-Cm 'https://Trello.com/c/AbCd1234'))) 'host case'
    Assert-Equal '42' (Join-Keys (New-Tr 'deck' 'https://cloud.example.it') @((New-Cm 'https://cloud.example.it/apps/deck/card/42'))) 'deck card'
}
if ($script:HasGit) {
function Set-DlTracker($e, $tracker) {
    Write-EnesiProfile $e.Repo ([pscustomobject]@{ schema = 1; stack = 'laravel'; root_app = '.'; verify = [pscustomobject]@{}; tracker = $tracker; onboarded_with = 'enesi-method 0.2.0' }) | Out-Null
    Invoke-G $e.Repo @('add', '-A'); Invoke-G $e.Repo @('commit', '-q', '-m', 'profile'); Save-ProfileApproval $e.Repo $e.Home
}
Test-Case 'tickets: Get-DeliveryState without tracker has empty Tickets' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f.txt' 'x' 'PROJ-1 work'
    $s = Get-DS $e; Assert-True ($s.Tickets -is [string[]]) 'type'; Assert-Equal 0 $s.Tickets.Count 'no tracker'
}
Test-Case 'tickets: Get-DeliveryState with Jira tracker: one key, then zero keys' {
    $e = New-DeliveryEnv; Set-DlTracker $e ([pscustomobject]@{ type = 'jira'; ref = 'PROJ' })
    Invoke-G $e.Repo @('push', '-q'); Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    Add-Commit $e.Repo 'f.txt' 'x' 'no key here'
    $s = Get-DS $e; Assert-True ($s.Tickets -is [string[]]) 'type0'; Assert-Equal 0 $s.Tickets.Count 'zero'
    Add-Commit $e.Repo 'g.txt' 'y' 'PROJ-9 work'
    $s = Get-DS $e; Assert-True ($s.Tickets -is [string[]]) 'type1'; Assert-Equal 1 $s.Tickets.Count 'one'; Assert-Equal 'PROJ-9' $s.Tickets[0] 'key'
    $old = @($env:CLAUDE_PROJECT_DIR, $env:CLAUDE_CONFIG_DIR); $env:CLAUDE_PROJECT_DIR = $e.Repo; $env:CLAUDE_CONFIG_DIR = $e.Home
    try { $r = Invoke-External (Get-Process -Id $PID).Path @('-NoProfile', '-File', (Join-Path $root 'scripts/check.ps1'), '-Mode', 'Delivery') '' 120 }
    finally { $env:CLAUDE_PROJECT_DIR = $old[0]; $env:CLAUDE_CONFIG_DIR = $old[1] }
    Assert-Equal 0 $r.ExitCode "exit ($($r.Stderr))"
    Assert-True ([string]$r.Stdout -match '"Tickets":\s*\[\s*"PROJ-9"\s*\]') 'json array'
    Remove-Item -LiteralPath ($r.Stdout | ConvertFrom-Json).DiffDir -Recurse -Force -ErrorAction SilentlyContinue
}
}
