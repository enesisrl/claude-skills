# Uses New-Profile / New-Site from profile.tests.ps1 and detect.tests.ps1 (loaded earlier, sorted by name).
function New-TrackerProfile($tracker) { $p = New-Profile; $p | Add-Member -NotePropertyName tracker -NotePropertyValue $tracker; return $p }
function New-Tracker($type = 'jira', $ref = 'PROJ', $states = $null) { [pscustomobject]@{ type = $type; ref = $ref; states = $states } }

Test-Case 'tracker: absent or null is valid' {
    Assert-Equal 0 @(Test-EnesiProfile (New-Profile)).Count 'absent'
    Assert-Equal 0 @(Test-EnesiProfile (New-TrackerProfile $null)).Count 'null'
}
Test-Case 'tracker: valid jira, trello, github, with url and states' {
    foreach ($t in 'jira', 'trello', 'github') { Assert-Equal 0 @(Test-EnesiProfile (New-TrackerProfile (New-Tracker $t 'X'))).Count $t }
    $tr = [pscustomobject]@{ type = 'github'; ref = 'a/b'; url = 'https://github.com/a/b'; states = [pscustomobject]@{ start = 'In progress'; delivered = 'Done' } }
    Assert-Equal 0 @(Test-EnesiProfile (New-TrackerProfile $tr)).Count 'full'
}
Test-Case 'tracker: deck with an https Nextcloud base URL' {
    Assert-Equal 0 @(Test-EnesiProfile (New-TrackerProfile ([pscustomobject]@{ type = 'deck'; ref = 'https://cloud.example.com'; board = '12'; states = [pscustomobject]@{ start = 'Doing'; delivered = 'Done' } }))).Count 'ok'
    foreach ($r in 'http://cloud.example.com', 'cloud.example.com', 'HTTPS:/x') { Assert-True (@(Test-EnesiProfile (New-TrackerProfile (New-Tracker 'deck' $r))).Count -gt 0) "bad [$r]" }
}
Test-Case 'tracker: bad type, ref, url, states' {
    Assert-True (@(Test-EnesiProfile (New-TrackerProfile (New-Tracker 'asana' 'X'))).Count -gt 0) 'type'
    Assert-True (@(Test-EnesiProfile (New-TrackerProfile (New-Tracker 'jira' ''))).Count -gt 0) 'empty ref'
    Assert-True (@(Test-EnesiProfile (New-TrackerProfile (New-Tracker 'jira' 5))).Count -gt 0) 'non-string ref'
    Assert-True (@(Test-EnesiProfile (New-TrackerProfile ([pscustomobject]@{ type = 'jira'; ref = 'P'; url = 3 }))).Count -gt 0) 'url'
    $bad = [pscustomobject]@{ start = 5 }
    Assert-True (@(Test-EnesiProfile (New-TrackerProfile (New-Tracker 'jira' 'P' $bad))).Count -gt 0) 'states.start'
    $bad = [pscustomobject]@{ delivered = @('a') }
    Assert-True (@(Test-EnesiProfile (New-TrackerProfile (New-Tracker 'jira' 'P' $bad))).Count -gt 0) 'states.delivered'
    Assert-True (@(Test-EnesiProfile (New-TrackerProfile 'jira')).Count -gt 0) 'not an object'
}
Test-Case 'tracker: Write puts tracker after verify, stable and round-trips' {
    $d = New-Site @{}
    $tr = [pscustomobject]@{ type = 'jira'; ref = 'PROJ'; url = 'https://x.atlassian.net/browse/PROJ'; states = [pscustomobject]@{ start = 'In Progress'; delivered = 'Done' } }
    $path = Write-EnesiProfile $d (New-TrackerProfile $tr); $first = [IO.File]::ReadAllText($path)
    $null = Write-EnesiProfile $d ([IO.File]::ReadAllText($path) | ConvertFrom-Json); $second = [IO.File]::ReadAllText($path)
    $back = $first | ConvertFrom-Json; Remove-Item -Recurse -Force $d
    Assert-True ($first.IndexOf('"tracker"') -gt $first.IndexOf('"verify"')) 'after verify'
    Assert-True ($first.IndexOf('"tracker"') -lt $first.IndexOf('"onboarded_with"')) 'before onboarded_with'
    Assert-Equal 'jira|PROJ|In Progress|Done' ($back.tracker.type + '|' + $back.tracker.ref + '|' + $back.tracker.states.start + '|' + $back.tracker.states.delivered) 'fields'
    Assert-Equal $first $second 'idempotent'
}
Test-Case 'tracker: Write omits the key when tracker is null or absent' {
    $d = New-Site @{}
    $a = Write-EnesiProfile $d (New-TrackerProfile $null); $ta = [IO.File]::ReadAllText($a) | ConvertFrom-Json
    $null = Write-EnesiProfile $d (New-Profile); $tb = [IO.File]::ReadAllText($a) | ConvertFrom-Json; Remove-Item -Recurse -Force $d
    Assert-True ($null -eq $ta.tracker) 'null tracker'; Assert-True ($null -eq $tb.tracker) 'no tracker'
}
Test-Case 'tracker: TrackerHint from .git/config origin' {
    foreach ($u in 'git@github.com:enesisrl/claude-skills.git', 'https://github.com/enesisrl/claude-skills', 'https://github.com/enesisrl/claude-skills.git', 'ssh://git@github.com/enesisrl/claude-skills.git') {
        $d = New-Site @{ '.git/config' = "[core]`n`trepositoryformatversion = 0`n[remote `"origin`"]`n`turl = $u`n`tfetch = +refs/heads/*:refs/remotes/origin/*" }
        $h = (Get-SiteInfo $d).TrackerHint; Remove-Item -Recurse -Force $d
        Assert-Equal 'github|enesisrl/claude-skills' ($h.type + '|' + $h.ref) $u
    }
}
Test-Case 'tracker: TrackerHint null for non-GitHub, no origin, no git' {
    $d = New-Site @{ '.git/config' = "[remote `"origin`"]`n`turl = git@gitlab.com:a/b.git" }; $h = (Get-SiteInfo $d).TrackerHint; Remove-Item -Recurse -Force $d
    Assert-True ($null -eq $h) 'gitlab'
    $d = New-Site @{ '.git/config' = "[remote `"upstream`"]`n`turl = git@github.com:a/b.git" }; $h = (Get-SiteInfo $d).TrackerHint; Remove-Item -Recurse -Force $d
    Assert-True ($null -eq $h) 'not origin'
    $d = New-Site @{}; $h = (Get-SiteInfo $d).TrackerHint; Remove-Item -Recurse -Force $d
    Assert-True ($null -eq $h) 'no git'
}
Test-Case 'tracker: optional board validated and written' {
    Assert-Equal 0 @(Test-EnesiProfile (New-TrackerProfile ([pscustomobject]@{ type = 'jira'; ref = 'P'; board = '42' }))).Count 'ok'
    foreach ($b in '', 7) { Assert-True (@(Test-EnesiProfile (New-TrackerProfile ([pscustomobject]@{ type = 'jira'; ref = 'P'; board = $b }))).Count -gt 0) "bad [$b]" }
    $d = New-Site @{}; $path = Write-EnesiProfile $d (New-TrackerProfile ([pscustomobject]@{ type = 'github'; ref = 'a/b'; board = '3' }))
    $back = [IO.File]::ReadAllText($path) | ConvertFrom-Json; Remove-Item -Recurse -Force $d
    Assert-Equal '3' $back.tracker.board 'board'
}
