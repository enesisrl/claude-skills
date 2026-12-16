function New-Profile([hashtable]$over = @{}) {
    $p = [ordered]@{
        schema = 1; stack = 'master-laravel'; root_app = 'private'
        verify = [ordered]@{
            test   = [pscustomobject]@{ cmd = @('{php}', 'artisan', 'test'); cwd = 'private'; required = $true }
            format = [pscustomobject]@{ cmd = @('{php}', 'vendor/bin/pint', '--test'); cwd = '.'; required = $false }
            static = $null; build = $null
            audit  = [pscustomobject]@{ cmd = @('{composer}', 'audit'); cwd = 'private'; required = $true }
        }
        onboarded_with = 'enesi-method 0.2.0'
    }
    foreach ($k in $over.Keys) { $p[$k] = $over[$k] }
    return [pscustomobject]$p
}
function New-Entry($cmd, $cwd = '.', $req = $false) { [pscustomobject]@{ cmd = $cmd; cwd = $cwd; required = $req } }
function Test-Verify($entry) { @(Test-EnesiProfile (New-Profile @{ verify = [pscustomobject]@{ test = $entry } })) }

Test-Case 'profile: valid has no problems' { Assert-Equal 0 @(Test-EnesiProfile (New-Profile)).Count 'problems' }
Test-Case 'profile: bad schema, stack, root_app' {
    Assert-True (@(Test-EnesiProfile (New-Profile @{ schema = 2 })).Count -gt 0) 'schema'
    Assert-True (@(Test-EnesiProfile (New-Profile @{ stack = 'rails' })).Count -gt 0) 'stack'
    foreach ($r in '..', 'a/../b', '/x', 'C:\x', 'C:/x', '\\srv\x', '~', '') {
        Assert-True (@(Test-EnesiProfile (New-Profile @{ root_app = $r })).Count -gt 0) "root_app [$r]"
    }
    Assert-Equal 0 @(Test-EnesiProfile (New-Profile @{ root_app = '.' })).Count 'dot ok'
}
Test-Case 'profile: unknown verify key' {
    $p = New-Profile @{ verify = [pscustomobject]@{ lint = $null } }
    Assert-True (@(Test-EnesiProfile $p).Count -gt 0) 'lint'
}
Test-Case 'profile: cmd shape' {
    Assert-True ((Test-Verify (New-Entry 'php artisan test')).Count -gt 0) 'string cmd'
    Assert-True ((Test-Verify (New-Entry @())).Count -gt 0) 'empty cmd'
    Assert-True ((Test-Verify (New-Entry @('{ruby}', 'x'))).Count -gt 0) 'unknown placeholder'
    Assert-True ((Test-Verify (New-Entry @('{php}', '{php}'))).Count -gt 0) 'placeholder not first'
    Assert-True ((Test-Verify (New-Entry @('x', '{env}'))).Count -gt 0) 'token in args'
    Assert-Equal 0 (Test-Verify (New-Entry @('{npm}', 'run', 'build'))).Count 'npm ok'
}
Test-Case 'profile: cwd and required' {
    foreach ($c in '..', '../x', 'a/..', '/x', 'C:\x', 'C:/x', '\\srv\x', '~', '') {
        Assert-True ((Test-Verify (New-Entry @('{php}', 'a') $c)).Count -gt 0) "cwd [$c]"
    }
    Assert-True ((Test-Verify (New-Entry $null '.' $true)).Count -gt 0) 'required on null cmd'
    Assert-True ((Test-Verify (New-Entry @('{php}', 'a') '.' 'yes')).Count -gt 0) 'required not bool'
}
Test-Case 'profile: Write refuses invalid, writes nothing' {
    $d = New-Site @{}
    $threw = $false; try { Write-EnesiProfile $d (New-Profile @{ schema = 9 }) | Out-Null } catch { $threw = $true }
    $exists = Test-Path -LiteralPath (Join-Path $d '.enesi'); Remove-Item -Recurse -Force $d
    Assert-True $threw 'threw'; Assert-True (-not $exists) 'nothing written'
}
Test-Case 'profile: Write is BOM-free, round-trips, deterministic' {
    $d = New-Site @{}
    $path = Write-EnesiProfile $d (New-Profile)
    $b = [IO.File]::ReadAllBytes($path); $first = [IO.File]::ReadAllText($path)
    $back = $first | ConvertFrom-Json
    $null = Write-EnesiProfile $d (New-Profile); $second = [IO.File]::ReadAllText($path)
    Remove-Item -Recurse -Force $d
    Assert-True (-not ($b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF)) 'no BOM'
    Assert-True ($path -like '*progetto.json') 'path'
    Assert-Equal 'master-laravel' $back.stack 'stack'
    Assert-Equal '{php}|artisan|test' ($back.verify.test.cmd -join '|') 'cmd array'
    Assert-Equal 0 @(Test-EnesiProfile $back).Count 'reread valid'
    Assert-Equal $first $second 'deterministic'
}
Test-Case 'profile: single-element cmd stays an array' {
    $d = New-Site @{}
    $p = New-Profile @{ verify = [pscustomobject]@{ audit = (New-Entry @('{composer}') '.' $false) } }
    $path = Write-EnesiProfile $d $p; $txt = [IO.File]::ReadAllText($path); Remove-Item -Recurse -Force $d
    Assert-True ($txt -match '"cmd":\s*\[') 'array'
}
Test-Case 'profile: unknown keys rejected at every level' {
    $p = New-Profile; $p | Add-Member -NotePropertyName extra -NotePropertyValue 1
    Assert-True (@(Test-EnesiProfile $p) -contains 'extra : unknown key') 'top'
    $p = New-Profile; $p | Add-Member -NotePropertyName tracker -NotePropertyValue ([pscustomobject]@{ type = 'jira'; ref = 'P'; token = 'x' })
    Assert-True (@(Test-EnesiProfile $p) -contains 'tracker.token : unknown key') 'tracker'
    $p = New-Profile; $p | Add-Member -NotePropertyName tracker -NotePropertyValue ([pscustomobject]@{ type = 'jira'; ref = 'P'; states = [pscustomobject]@{ start = 'a'; review = 'b' } })
    Assert-True (@(Test-EnesiProfile $p) -contains 'tracker.states.review : unknown key') 'states'
    $e = [pscustomobject]@{ cmd = @('{php}', 'a'); cwd = '.'; required = $false; timout = 60 }
    Assert-True (@(Test-EnesiProfile (New-Profile @{ verify = [pscustomobject]@{ test = $e } })) -contains 'verify.test.timout : unknown key') 'verify entry'
}
Test-Case 'profile: verify required as an object, onboarded_with a string' {
    $p = New-Profile; $p.PSObject.Properties.Remove('verify')
    Assert-True (@(Test-EnesiProfile $p).Count -gt 0) 'verify missing'
    Assert-True (@(Test-EnesiProfile (New-Profile @{ verify = 'x' })).Count -gt 0) 'verify string'
    Assert-True (@(Test-EnesiProfile (New-Profile @{ verify = $null })).Count -gt 0) 'verify null'
    Assert-True (@(Test-EnesiProfile (New-Profile @{ onboarded_with = 3 })).Count -gt 0) 'onboarded_with number'
    $p = New-Profile; $p.PSObject.Properties.Remove('onboarded_with')
    Assert-True (@(Test-EnesiProfile $p).Count -gt 0) 'onboarded_with missing'
}
Test-Case 'profile: plans_dir optional, relative with /, kept by the serializer' {
    Assert-Equal 0 @(Test-EnesiProfile (New-Profile @{ plans_dir = 'private/docs/piani' })).Count 'valid'
    foreach ($v in '../x', 'a/../b', '/abs', 'C:\x', 'C:/x', '', 'a\b', '.', './x', 'a//b', '~/x', "docs/piani`nx", "docs/piani`n", 'docs/piani:x', 'docs./piani', '.git/x', '.GIT/x', '.git', '.enesi/tmp/x', '.enesi/tmp', 'a b') {
        Assert-True (@(Test-EnesiProfile (New-Profile @{ plans_dir = $v })).Count -gt 0) "plans_dir [$v]"
    }
    Assert-True (@(Test-EnesiProfile (New-Profile @{ plans_dir = 3 })).Count -gt 0) 'number'
    Assert-True (@(Test-EnesiProfile (New-Profile @{ plans_dir = $null })).Count -gt 0) 'null'
    $d = New-Site @{}
    $txt = [IO.File]::ReadAllText((Write-EnesiProfile $d (New-Profile @{ plans_dir = 'private/docs/piani' }))); Remove-Item -Recurse -Force $d
    $back = $txt | ConvertFrom-Json
    Assert-Equal 'private/docs/piani' $back.plans_dir 'round-trip'; Assert-Equal 0 @(Test-EnesiProfile $back).Count 'reread valid'
    Assert-True (-not ((ConvertTo-EnesiProfileText (New-Profile)) -match 'plans_dir')) 'absent stays absent'
}
Test-Case 'profile: Get-PlansDir default and value' {
    Assert-Equal 'docs/piani' (Get-PlansDir (New-Profile)) 'default'
    Assert-Equal 'docs/piani' (Get-PlansDir $null) 'no profile'
    Assert-Equal 'private/docs/piani' (Get-PlansDir (New-Profile @{ plans_dir = 'private/docs/piani' })) 'value'
    Assert-Equal 'private/docs/piani' (Get-PlansDir (New-Profile @{ plans_dir = 'private/docs/piani/' })) 'no trailing slash'
}
