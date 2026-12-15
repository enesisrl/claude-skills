# Ticket keys found in commit text (untrusted: regex only).
function New-Tr([string]$type, [string]$ref) { [pscustomobject]@{ type = $type; ref = $ref } }
function New-Cm([string]$s, [string]$b = '') { [pscustomobject]@{ Id = 'x'; Author = 'T'; Subject = $s; Body = $b } }
function Join-Keys($t, $c) { (@(Get-TicketKeys $t $c) -join ',') }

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
if ($script:HasGit) {
Test-Case 'tickets: Get-DeliveryState exposes Tickets (empty without tracker)' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'f.txt' 'x' 'PROJ-1 work'
    Assert-Equal 0 @((Get-DS $e).Tickets).Count 'no tracker'
}
}
