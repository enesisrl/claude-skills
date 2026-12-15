function New-ApprovalEnv {
    $b = Join-Path ([IO.Path]::GetTempPath()) ("enesi ap " + [guid]::NewGuid().ToString('N'))
    $root = Join-Path $b ('sito ' + [char]0xE8 + ' prova')
    New-Item -ItemType Directory -Path $root | Out-Null
    Write-EnesiProfile $root ([pscustomobject]@{ schema = 1; stack = 'master-laravel'; root_app = '.'; verify = [pscustomobject]@{}; onboarded_with = 'enesi-method 0.2.0' }) | Out-Null
    [pscustomobject]@{ Root = $root; Home = (Join-Path $b 'home') }
}
function Set-LocalJson($e, [string]$json) {
    $d = Join-Path $e.Home 'enesi-method'
    New-Item -ItemType Directory -Force -Path $d | Out-Null
    [IO.File]::WriteAllText((Join-Path $d 'locale.json'), $json, (New-Object Text.UTF8Encoding $false))
}

Test-Case 'approval: hash is sha256 hex, null when missing' {
    $e = New-ApprovalEnv
    Assert-True ((Get-ProfileHash $e.Root) -cmatch '^[0-9a-f]{64}$') 'hex'
    Assert-True ($null -eq (Get-ProfileHash (Join-Path $e.Root 'nope'))) 'missing'
}
Test-Case 'approval: saved then approved, creates folder, no BOM' {
    $e = New-ApprovalEnv
    Assert-True (-not (Test-ProfileApproved $e.Root $e.Home)) 'no file'
    Save-ProfileApproval $e.Root $e.Home
    Assert-True (Test-ProfileApproved $e.Root $e.Home) 'approved'
    Assert-True (Test-ProfileApproved ($e.Root + [IO.Path]::DirectorySeparatorChar) $e.Home) 'trailing sep'
    $bytes = [IO.File]::ReadAllBytes((Join-Path $e.Home 'enesi-method/approvati.json'))
    Assert-True ($bytes[0] -ne 0xEF) 'bom'
}
Test-Case 'approval: one changed byte revokes' {
    $e = New-ApprovalEnv
    Save-ProfileApproval $e.Root $e.Home
    $p = Join-Path $e.Root '.enesi/progetto.json'
    [IO.File]::AppendAllText($p, ' ')
    Assert-True (-not (Test-ProfileApproved $e.Root $e.Home)) 'changed'
}
Test-Case 'approval: other roots kept, corrupt file is empty' {
    $e = New-ApprovalEnv
    Save-ProfileApproval $e.Root $e.Home
    $e2 = New-ApprovalEnv
    Save-ProfileApproval $e2.Root $e.Home
    Assert-True (Test-ProfileApproved $e.Root $e.Home) 'first kept'
    [IO.File]::WriteAllText((Join-Path $e.Home 'enesi-method/approvati.json'), '{ not json', (New-Object Text.UTF8Encoding $false))
    Assert-True (-not (Test-ProfileApproved $e.Root $e.Home)) 'corrupt'
    Save-ProfileApproval $e.Root $e.Home
    Assert-True (Test-ProfileApproved $e.Root $e.Home) 'rewritten'
    Assert-True (Test-Path -LiteralPath (Join-Path $e.Home 'enesi-method/approvati.json.bak')) 'backup'
}
Test-Case 'approval: windows matches case-insensitively' {
    if ((Get-CurrentOs) -ne 'windows') { return }
    $e = New-ApprovalEnv
    Save-ProfileApproval $e.Root $e.Home
    Assert-True (Test-ProfileApproved $e.Root.ToUpper() $e.Home) 'upper'
}
Test-Case 'tool path: project, tools, default, corrupt' {
    $e = New-ApprovalEnv
    Assert-Equal 'php' (Resolve-ToolPath 'php' $e.Root $e.Home) 'default'
    $r = ConvertTo-Json $e.Root
    Set-LocalJson $e ('{"tools":{"php":"/g/php","node":"/g/node"},"projects":{' + $r + ':{"php":"/p/php"}}}')
    Assert-Equal '/p/php' (Resolve-ToolPath 'php' $e.Root $e.Home) 'project'
    Assert-Equal '/p/php' (Resolve-ToolPath 'php' ($e.Root + [IO.Path]::DirectorySeparatorChar) $e.Home) 'trailing sep'
    Assert-Equal '/g/node' (Resolve-ToolPath 'node' $e.Root $e.Home) 'tools'
    Assert-Equal 'npm' (Resolve-ToolPath 'npm' $e.Root $e.Home) 'unset'
    Set-LocalJson $e '{ broken'
    Assert-Equal 'php' (Resolve-ToolPath 'php' $e.Root $e.Home) 'corrupt'
}
