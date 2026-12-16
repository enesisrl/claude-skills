function New-Entry($id, $version, $enabled, $scope = 'local', $path = '/x/emanuele') {
    [pscustomobject]@{ id = $id; version = $version; enabled = $enabled; scope = $scope; projectPath = $path }
}
function Has($r, [string]$text) { (@($r.Problems) -join "`n").Contains($text) }

Test-Case 'Get-NumericVersion plain' { Assert-Equal '0.2.0' (Get-NumericVersion '0.2.0') 'v' }
Test-Case 'Get-NumericVersion suffix' { Assert-Equal '1.0.0' (Get-NumericVersion '1.0.0-b5b01ac4f889') 'v' }
Test-Case 'Get-NumericVersion hash is null' { Assert-True ($null -eq (Get-NumericVersion 'b5b01ac4f889-abb48b51')) 'null' }

Test-Case 'no entries -> not installed' {
    $r = Test-PluginRule @() 'egm@egm' '0.2.0'
    Assert-True (-not $r.Ok) 'Ok'; Assert-True (Has $r 'not installed') 'msg'
}
Test-Case 'all disabled -> not enabled' {
    $r = Test-PluginRule @((New-Entry 'egm@egm' '0.2.0' $false), (New-Entry 'egm@egm' '0.2.0' $false)) 'egm@egm' '0.2.0'
    Assert-True (-not $r.Ok) 'Ok'; Assert-True (Has $r 'not enabled') 'msg'
}
Test-Case 'old entry -> uninstall hint with folder' {
    $r = Test-PluginRule @((New-Entry 'egm@egm' '0.2.0' $true 'local' '/y/a'), (New-Entry 'egm@egm' '0.1.1' $true)) 'egm@egm' '0.2.0'
    Assert-True (-not $r.Ok) 'Ok'
    Assert-True (Has $r '0.1.1') 'version'; Assert-True (Has $r '/x/emanuele') 'path'
    Assert-True (Has $r 'claude plugin uninstall egm@egm --scope local') 'cmd'
}
Test-Case 'unreadable version' {
    $r = Test-PluginRule @(New-Entry 'egm@egm' 'b5b01ac4f889-abb48b51' $true) 'egm@egm' '0.2.0'
    Assert-True (-not $r.Ok) 'Ok'; Assert-True (Has $r 'unreadable version') 'msg'
}
Test-Case 'other marketplace does not count' {
    $r = Test-PluginRule @(New-Entry 'egm@altro-marketplace' '0.3.0' $true) 'egm@egm' '0.2.0'
    Assert-True (-not $r.Ok) 'Ok'; Assert-True (Has $r 'not installed') 'msg'
}
Test-Case 'user scope has no folder' {
    $r = Test-PluginRule @((New-Entry 'egm@egm' '0.1.0' $true 'user' $null)) 'egm@egm' '0.2.0'
    Assert-True (Has $r 'claude plugin uninstall egm@egm --scope user') 'cmd'
    Assert-True (-not (Has $r 'cd ')) 'no cd'
}
Test-Case 'compliant -> Ok' {
    $r = Test-PluginRule @(New-Entry 'egm@egm' '0.2.0' $true) 'egm@egm' '0.2.0'
    Assert-True $r.Ok 'Ok'; Assert-Equal 0 @($r.Problems).Count 'problems'
}
Test-Case 'empty list and single object do not throw' {
    $a = Test-PluginRule @() 'egm@egm' '0.2.0'
    $b = Test-PluginRule (New-Entry 'egm@egm' '0.2.0' $true) 'egm@egm' '0.2.0'
    $c = Test-PluginRule $null 'egm@egm' '0.2.0'
    Assert-True (-not $a.Ok) 'a'; Assert-True $b.Ok 'b'; Assert-True (-not $c.Ok) 'c'
}

$script:Obs = @([pscustomobject]@{ id = 'laravel-method@enesi-claude-skills'; why = 'replaced by enesi-method (tdd, consegna, revisore)' })
Test-Case 'obsolete: user scope -> warning with uninstall command' {
    $w = @(Get-ObsoleteWarnings @(New-Entry 'laravel-method@enesi-claude-skills' '1.0.0' $true 'user' $null) $script:Obs)
    Assert-Equal 1 $w.Count 'count'
    Assert-True ($w[0].Contains('claude plugin uninstall laravel-method@enesi-claude-skills --scope user')) "line [$($w[0])]"
    Assert-True ($w[0].Contains('obsolete (replaced by enesi-method')) 'why'
}
Test-Case 'obsolete: local scope -> cd into the project first' {
    $w = @(Get-ObsoleteWarnings @(New-Entry 'laravel-method@enesi-claude-skills' '1.0.0' $false 'local' '/p/x') $script:Obs)
    Assert-True ($w[0].Contains('cd "/p/x"; claude plugin uninstall laravel-method@enesi-claude-skills --scope local')) "line [$($w[0])]"
}
Test-Case 'obsolete: not installed -> no warning' {
    Assert-Equal 0 @(Get-ObsoleteWarnings @() $script:Obs).Count 'count'
}
Test-Case 'obsolete: other id with same name from another marketplace -> no warning' {
    Assert-Equal 0 @(Get-ObsoleteWarnings @(New-Entry 'laravel-method@altro' '1.0.0' $true 'user' $null) $script:Obs).Count 'count'
}
