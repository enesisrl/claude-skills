# Delivery files, Cleanup and Deck (uses New-DeliveryEnv, Invoke-G, Add-Commit, New-Home, Invoke-ModeChild; fake HTTP, no network).
$tmpRoot = [IO.Path]::GetTempPath()
if ($script:HasGit) {
Test-Case 'consegna: Delivery writes reviewer files in DiffDir and prints a compact state' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat')
    Add-Commit $e.Repo 'f1.txt' 'one' "first`n`nbody secret-ish line"; Add-Commit $e.Repo 'composer.lock' '{}' 'lock'
    $s = Get-DS $e; $w = Write-DeliveryFiles $s; $c = Get-DeliveryCompact $s $w
    $json = ConvertTo-Json -InputObject $c -Depth 4
    $names = 'commits.txt,files.txt,skipped.txt,mappa.txt,references'
    Assert-Equal $names ($w -join ',') 'names'
    foreach ($n in $w) { Assert-True (Test-Path (Join-Path $e.Out $n)) "file $n" }
    $src = Join-Path (Split-Path -Parent $script:LibDir) 'references'
    foreach ($f in @(Get-ChildItem -LiteralPath $src -Filter '*.md')) {
        Assert-Equal ([IO.File]::ReadAllText($f.FullName)) ([IO.File]::ReadAllText((Join-Path $e.Out "references/$($f.Name)"))) "copy $($f.Name)"
    }
    $bytes = [IO.File]::ReadAllBytes((Join-Path $e.Out 'commits.txt')); Assert-True ($bytes[0] -ne 0xEF) 'no BOM'
    Assert-True ([IO.File]::ReadAllText((Join-Path $e.Out 'commits.txt')) -like '*body secret-ish line*') 'body in file'
    Assert-True ([IO.File]::ReadAllText((Join-Path $e.Out 'skipped.txt')) -like "composer.lock`tlock file*") 'skipped'
    Assert-True ([IO.File]::ReadAllText((Join-Path $e.Out 'mappa.txt')) -match "f1\.txt`t0001-f1\.txt\.diff") 'map'
    Assert-True (-not (Test-Path (Join-Path $e.Out 'stato.json'))) 'no state file'
    Assert-True ($json -notlike '*secret-ish*' -and $json -notmatch '"Files":\s*\[' -and $json -notlike '*"Body"*' -and $json -notlike '*"Author"*') 'compact'
    Assert-Equal 2 $c.Counts.Commits 'count'; Assert-Equal 1 $c.Counts.Skipped 'skipped count'
    Assert-True ($json -match '"Subjects":\s*\[') 'subjects array'
}
Test-Case 'consegna: all files skipped -> mappa.txt says nessuno' {
    $e = New-DeliveryEnv; Invoke-G $e.Repo @('checkout', '-q', '-b', 'feat'); Add-Commit $e.Repo 'composer.lock' '{}' 'lock'
    $s = Get-DS $e; $null = Write-DeliveryFiles $s
    Assert-Equal "(nessuno)`n" ([IO.File]::ReadAllText((Join-Path $e.Out 'mappa.txt'))) 'map'
}
}

Test-Case 'cleanup: removes only enesi-consegna-* directly under <root>/.enesi/tmp' {
    $p = Join-Path $tmpRoot ('enesi cl ' + [guid]::NewGuid().ToString('N')); $t = Join-Path $p '.enesi/tmp'
    $ok = Join-Path $t ('enesi-consegna-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $ok | Out-Null
    [IO.File]::WriteAllText((Join-Path $ok 'x'), 'x')
    $other = Join-Path $t ('keep-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $other | Out-Null
    $nested = Join-Path $other 'enesi-consegna-x'; New-Item -ItemType Directory -Path $nested | Out-Null
    $old = Join-Path $tmpRoot ('enesi-consegna-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $old | Out-Null
    $r1 = Invoke-ModeChild 'Cleanup' '' $p $p "-Dir `"$other`""
    $r2 = Invoke-ModeChild 'Cleanup' '' $p $p "-Dir `"$nested`""
    $r3 = Invoke-ModeChild 'Cleanup' '' $p $p "-Dir `"$t`""
    $r6 = Invoke-ModeChild 'Cleanup' '' $p $p "-Dir `"$old`""
    $r4 = Invoke-ModeChild 'Cleanup' '' $p $p "-Dir `"$ok`""
    $r5 = Invoke-ModeChild 'Cleanup' '' $p $p ''
    $kept = (Test-Path $other) -and (Test-Path $nested) -and (Test-Path $old); $gone = -not (Test-Path $ok)
    Remove-Item -Recurse -Force $p, $old
    Assert-Equal 1 $r1.ExitCode 'wrong name'; Assert-Equal 1 $r2.ExitCode 'wrong parent'; Assert-Equal 1 $r3.ExitCode 'tmp itself'
    Assert-Equal 1 $r6.ExitCode 'old system temp location'
    Assert-Equal 0 $r4.ExitCode "ok [$($r4.Stderr)]"; Assert-Equal 0 $r5.ExitCode 'no dir: nothing left'; Assert-True ($kept -and $gone) 'effects'
}
Test-Case 'cleanup: without -Dir removes every enesi-consegna-* under <root>/.enesi/tmp' {
    $p = Join-Path $tmpRoot ('enesi cl ' + [guid]::NewGuid().ToString('N')); $t = Join-Path $p '.enesi/tmp'
    $r0 = Invoke-ModeChild 'Cleanup' '' $p $p ''
    $a = Join-Path $t 'enesi-consegna-a'; $b = Join-Path $t 'enesi-consegna-b'; $keep = Join-Path $t 'keep'
    New-Item -ItemType Directory -Path $a, $b, $keep, (Join-Path $keep 'enesi-consegna-n') | Out-Null
    [IO.File]::WriteAllText((Join-Path $a 'x'), 'x'); [IO.File]::WriteAllText((Join-Path $t 'enesi-consegna-file'), 'x')
    $r1 = Invoke-ModeChild 'Cleanup' '' $p $p ''
    $gone = -not (Test-Path $a) -and -not (Test-Path $b); $kept = (Test-Path (Join-Path $keep 'enesi-consegna-n')) -and (Test-Path (Join-Path $t 'enesi-consegna-file'))
    Remove-Item -Recurse -Force $p
    Assert-Equal 0 $r0.ExitCode "no tmp [$($r0.Stderr)]"; Assert-Equal "Cleanup done: 0 removed`n" $r0.Stdout 'zero'
    Assert-Equal 0 $r1.ExitCode "ExitCode [$($r1.Stderr)]"; Assert-Equal "Cleanup done: 2 removed`n" $r1.Stdout 'count'; Assert-True ($gone -and $kept) 'effects'
}
Test-Case 'cleanup: refused when .enesi/tmp or the delivery dir is a link' {
    $p = Join-Path $tmpRoot ('enesi cl ' + [guid]::NewGuid().ToString('N')); $out = Join-Path $tmpRoot ('enesi out ' + [guid]::NewGuid().ToString('N'))
    $victim = Join-Path $out ('enesi-consegna-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $victim, (Join-Path $p '.enesi') | Out-Null
    [IO.File]::WriteAllText((Join-Path $victim 'x'), 'x')
    $ok = $true; try { New-Item -ItemType SymbolicLink -Path (Join-Path $p '.enesi/tmp') -Target $out -ErrorAction Stop | Out-Null } catch { $ok = $false }
    if (-not $ok) { Remove-Item -Recurse -Force $p, $out; Write-Host 'SKIP symlink not creatable'; return }
    $r1 = Invoke-ModeChild 'Cleanup' '' $p $p "-Dir `"$(Join-Path $p (Join-Path '.enesi/tmp' (Split-Path -Leaf $victim)))`""
    $r3 = Invoke-ModeChild 'Cleanup' '' $p $p ''
    $k1 = Test-Path (Join-Path $victim 'x')
    (Get-Item -LiteralPath (Join-Path $p '.enesi/tmp') -Force).Delete()
    $t = Join-Path $p '.enesi/tmp'; New-Item -ItemType Directory -Path $t | Out-Null
    $lnk = Join-Path $t 'enesi-consegna-lnk'; New-Item -ItemType SymbolicLink -Path $lnk -Target $victim | Out-Null
    $r2 = Invoke-ModeChild 'Cleanup' '' $p $p "-Dir `"$lnk`""
    $k2 = Test-Path (Join-Path $victim 'x')
    (Get-Item -LiteralPath $lnk -Force).Delete(); Remove-Item -Recurse -Force $p, $out
    Assert-Equal 1 $r1.ExitCode 'tmp is a link'; Assert-Equal 1 $r3.ExitCode 'tmp is a link, no -Dir'; Assert-Equal 1 $r2.ExitCode 'dir is a link'; Assert-True ($k1 -and $k2) 'outside kept'
}

$script:DeckProf = '{"schema":1,"stack":"other","root_app":".","verify":{},"tracker":{"type":"deck","ref":"https://cloud.example.com","board":"7","states":{"delivered":"Fatto"}},"onboarded_with":"x"}'
function New-DeckEnv() {
    $d = New-Site @{ '.enesi/progetto.json' = $script:DeckProf }; $h = New-Home
    Save-ProfileApproval $d $h
    $null = Invoke-ModeChild 'Secret' $script:DeckIn $d $h
    [pscustomobject]@{ D = $d; H = $h }
}
function New-DeliveryTmp([string]$root) { $d = Join-Path $root ('.enesi/tmp/enesi-consegna-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $d | Out-Null; $d }
function New-FakeHttp($stacks) {
    $calls = New-Object System.Collections.Generic.List[object]; $script:Calls = $calls
    $st = $stacks
    return { param($method, $uri, $headers, [byte[]]$body)
        $calls.Add([pscustomobject]@{ Method = $method; Uri = $uri; Headers = $headers; Body = $(if ($null -ne $body) { [Text.Encoding]::UTF8.GetString($body) } else { $null }); Raw = $body })
        if ($method -eq 'GET') { return $st }
        return $null
    }.GetNewClosure()
}
$script:StacksJson = '[{"id":11,"title":"Da fare","cards":[{"id":42},{"id":43}]},{"id":12,"title":"Fatto","cards":[]}]'

Test-Case 'deck: comment is cut at 1000 chars, non-ASCII escaped, UTF-8 bytes, headers set, nothing printed' {
    $e = New-DeckEnv; $dd = New-DeliveryTmp $e.D; $f = Join-Path $dd 'c.txt'
    [IO.File]::WriteAllText($f, ('a' * 995 + [string][char]0xE0 + [char]0xE8 + [char]0xEC + 'xyz'), (New-Object Text.UTF8Encoding $false))
    $http = New-FakeHttp $null
    $out = Invoke-DeckAction $e.D $e.H '42' $f '' $http
    $c = $script:Calls[0]
    Remove-Item -Recurse -Force $e.D, $e.H
    Assert-Equal 1 $script:Calls.Count 'one call'; Assert-Equal 'POST' $c.Method 'method'
    Assert-Equal 'https://cloud.example.com/ocs/v2.php/apps/deck/api/v1.0/cards/42/comments' $c.Uri 'uri'
    Assert-Equal 'true' $c.Headers['OCS-APIRequest'] 'ocs header'
    $o = $c.Body | ConvertFrom-Json
    Assert-Equal 1000 $o.message.Length 'cut at 1000'
    Assert-True ($c.Body -match '\\u00e0\\u00e8\\u00ec') 'escaped'; Assert-True (@($c.Raw | Where-Object { $_ -gt 127 }).Count -eq 0) 'ascii bytes'
    Assert-True ($out -notlike "*$script:DeckPw*") 'no secret in output'
}
Test-Case 'deck: move resolves stacks by title and reorders into the destination stack' {
    $e = New-DeckEnv; $http = New-FakeHttp ($script:StacksJson | ConvertFrom-Json)
    $out = Invoke-DeckAction $e.D $e.H '42' '' 'Fatto' $http
    $c = $script:Calls.ToArray(); Remove-Item -Recurse -Force $e.D, $e.H
    Assert-Equal 'GET' $c[0].Method 'get'; Assert-Equal 'https://cloud.example.com/index.php/apps/deck/api/v1.0/boards/7/stacks' $c[0].Uri 'stacks uri'
    Assert-Equal 'PUT' $c[1].Method 'put'; Assert-Equal 'https://cloud.example.com/index.php/apps/deck/api/v1.0/boards/7/stacks/12/cards/42/reorder' $c[1].Uri 'reorder uri'
    $b = $c[1].Body | ConvertFrom-Json; Assert-Equal 12 $b.stackId 'dest'; Assert-Equal 0 $b.order 'order'
    Assert-Equal 'Card 42 moved to Fatto' $out 'out'
}
Test-Case 'deck: move to states.start is accepted' {
    $e = New-DeckEnv
    [IO.File]::WriteAllText((Join-Path $e.D '.enesi/progetto.json'), $script:DeckProf.Replace('"delivered":"Fatto"', '"start":"In corso","delivered":"Fatto"'))
    Save-ProfileApproval $e.D $e.H
    $http = New-FakeHttp ($script:StacksJson.Replace('"title":"Fatto"', '"title":"In corso"') | ConvertFrom-Json)
    $out = Invoke-DeckAction $e.D $e.H '42' '' 'In corso' $http
    $bad = ''; try { $null = Invoke-DeckAction $e.D $e.H '42' '' 'Altro' $http } catch { $bad = $_.Exception.Message }
    Remove-Item -Recurse -Force $e.D, $e.H
    Assert-Equal 'Card 42 moved to In corso' $out 'out'; Assert-True ($bad -like '*states.start or states.delivered*') 'refusal'
}
Test-Case 'deck: stacks returned as one array object (pwsh 7 Invoke-RestMethod) are still found' {
    $e = New-DeckEnv
    $calls = New-Object System.Collections.Generic.List[object]; $st = ($script:StacksJson | ConvertFrom-Json)
    $http = { param($method, $uri, $headers, [byte[]]$body) $calls.Add($method); if ($method -eq 'GET') { return ,$st }; $null }.GetNewClosure()
    $out = Invoke-DeckAction $e.D $e.H '42' '' 'Fatto' $http
    Remove-Item -Recurse -Force $e.D, $e.H
    Assert-Equal 'Card 42 moved to Fatto' $out 'out'; Assert-Equal 'GET,PUT' ($calls -join ',') 'calls'
}
Test-Case 'deck: refusals (wrong stack name, unknown card, bad id, both/neither args, no secret, unapproved) make no write' {
    $e = New-DeckEnv; $http = New-FakeHttp ($script:StacksJson | ConvertFrom-Json); $res = @{}
    foreach ($t in @(@('wrongname', '42', '', 'Altro'), @('nocard', '99', '', 'Fatto'), @('badid', '4x', '', 'Fatto'), @('both', '42', 'c.txt', 'Fatto'), @('neither', '42', '', ''))) {
        $res[$t[0]] = ''; try { $null = Invoke-DeckAction $e.D $e.H $t[1] $t[2] $t[3] $http } catch { $res[$t[0]] = $_.Exception.Message }
    }
    $writes = @($script:Calls | Where-Object { $_.Method -ne 'GET' }).Count
    $h2 = New-Home; $r2 = ''; try { $null = Invoke-DeckAction $e.D $h2 '42' '' 'Fatto' $http } catch { $r2 = $_.Exception.Message }
    $h3 = New-Home; Save-ProfileApproval $e.D $h3; $r3 = ''; try { $null = Invoke-DeckAction $e.D $h3 '42' '' 'Fatto' $http } catch { $r3 = $_.Exception.Message }
    Remove-Item -Recurse -Force $e.D, $e.H, $h2, $h3
    foreach ($k in $res.Keys) { Assert-True ($res[$k] -ne '') "$k refused" }
    Assert-Equal 0 $writes 'no write'; Assert-True ($r2 -like '*not approved*') 'unapproved'; Assert-True ($r3 -like '*secret not found*') 'no secret'
}
Test-Case 'deck: HTTP errors are reported without headers or credentials; card already in stack is a no-op' {
    $e = New-DeckEnv
    $bad = { param($m, $u, $h, $b) throw ('boom ' + $h['Authorization']) }
    $msg = ''; try { $null = Invoke-DeckAction $e.D $e.H '42' '' 'Fatto' $bad } catch { $msg = $_.Exception.Message }
    $http = New-FakeHttp ($script:StacksJson.Replace('"cards":[]', '"cards":[{"id":42}]').Replace('{"id":42},{"id":43}', '{"id":43}') | ConvertFrom-Json)
    $out = Invoke-DeckAction $e.D $e.H '42' '' 'Fatto' $http
    Remove-Item -Recurse -Force $e.D, $e.H
    Assert-True ($msg -like 'deck GET failed*' -and $msg -notlike '*Basic*' -and $msg -notlike '*boom*') "msg [$msg]"
    Assert-Equal 'Card 42 is already in Fatto' $out 'noop'; Assert-Equal 1 $script:Calls.Count 'only the GET'
}

Test-Case 'deck: -CommentFile outside a delivery dir is refused and nothing is sent' {
    $e = New-DeckEnv; $http = New-FakeHttp $null
    $outside = Join-Path $e.D 'c.txt'; [IO.File]::WriteAllText($outside, 'hi')
    $sec = Join-Path $e.H 'enesi-method/secrets.json'
    $nested = Join-Path (New-DeliveryTmp $e.D) 'sub'; New-Item -ItemType Directory -Path $nested | Out-Null; [IO.File]::WriteAllText((Join-Path $nested 'c.txt'), 'hi')
    $old = Join-Path $tmpRoot ('enesi-consegna-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Path $old | Out-Null; [IO.File]::WriteAllText((Join-Path $old 'c.txt'), 'hi')
    $r = @{}
    foreach ($t in @(@('project', $outside), @('secrets', $sec), @('nested', (Join-Path $nested 'c.txt')), @('missing', (Join-Path (Split-Path -Parent (Split-Path -Parent $nested)) 'nope.txt')), @('oldtemp', (Join-Path $old 'c.txt')))) {
        $r[$t[0]] = ''; try { $null = Invoke-DeckAction $e.D $e.H '42' $t[1] '' $http } catch { $r[$t[0]] = $_.Exception.Message }
    }
    $sent = $script:Calls.Count
    Remove-Item -Recurse -Force $e.D, $e.H, $old
    foreach ($k in $r.Keys) { Assert-True ($r[$k] -like '*delivery directory*' -or $r[$k] -like '*not a file*') "$k refused [$($r[$k])]" }
    Assert-Equal 0 $sent 'nothing sent'
}
Test-Case 'deck: trailing newline in card id refused; numeric card compare; no-response message; surrogate pair kept whole' {
    $e = New-DeckEnv; $dd = New-DeliveryTmp $e.D
    $bad = ''; try { $null = Invoke-DeckAction $e.D $e.H "42`n" '' 'Fatto' (New-FakeHttp $null) } catch { $bad = $_.Exception.Message }
    $http = New-FakeHttp ($script:StacksJson | ConvertFrom-Json)
    $out = Invoke-DeckAction $e.D $e.H '042' '' 'Fatto' $http
    $nr = ''; try { $null = Invoke-DeckAction $e.D $e.H '42' '' 'Fatto' { param($m, $u, $h, $b) throw 'x' } } catch { $nr = $_.Exception.Message }
    $f = Join-Path $dd 'c.txt'; $pair = [char]::ConvertFromUtf32(0x1F600)
    [IO.File]::WriteAllText($f, ('a' * 999 + $pair + 'b'), (New-Object Text.UTF8Encoding $false))
    $h2 = New-FakeHttp $null; $null = Invoke-DeckAction $e.D $e.H '42' $f '' $h2
    $m = ($script:Calls[0].Body | ConvertFrom-Json).message
    Remove-Item -Recurse -Force $e.D, $e.H
    Assert-Equal 'invalid card id' $bad 'newline'; Assert-Equal 'Card 042 moved to Fatto' $out 'numeric compare'
    Assert-Equal 'deck GET failed: no response' $nr 'no response'
    Assert-Equal 999 $m.Length 'cut before the high surrogate'
}
