# -Mode Design: read-only state for /enesi-method:progetta (links, CLAUDE.md line, EGM drafts, saved plans, approval).
$script:DsProf = '{"schema":1,"stack":"other","root_app":".","verify":{},"onboarded_with":"x"}'
function Get-DsLink([string]$path, [string]$target) {
    try { New-Item -ItemType SymbolicLink -Path $path -Target $target -ErrorAction Stop | Out-Null; return $true } catch { return $false }
}

Test-Case 'design: empty project -> nothing found, not approved' {
    $d = New-Site @{ 'index.php' = 'x' }; $h = New-Home
    $s = Get-DesignState $d $h
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 @($s.Links).Count 'links'; Assert-Equal '' $s.ClaudeMdLine 'line'; Assert-True (-not $s.GitIgnoreOk) 'gitignore'
    Assert-Equal 0 @($s.EgmFiles).Count 'egm'; Assert-Equal 0 @($s.RootEgmFiles).Count 'root egm'; Assert-Equal 0 @($s.Plans).Count 'plans'
    Assert-True (-not $s.ProfileApproved) 'approved'
}
Test-Case 'design: drafts, root EGM files, CLAUDE.md line, plans with ticket, approval' {
    $d = New-Site @{
        '.enesi/progetto.json' = $script:DsProf; 'CLAUDE.md' = "# P`nEGM artifact directory: .enesi/tmp/egm  `nx"
        '.enesi/tmp/egm/egm_lite_checklist.md' = 'c'; 'design_draft.md' = 'd'; 'zoom_out_report.md' = 'z'; 'README.md' = 'r'
        'docs/piani/2026-12-16-somma.md' = "Ticket: PROJ-7`nTaglia: piccolo`nData: 2026-12-16`n`nx"; 'docs/piani/2026-12-01-old.md' = 'senza intestazione'
    }
    [IO.File]::WriteAllText((Join-Path $d '.enesi/tmp/.gitignore'), "*`n")
    $h = New-Home; Save-ProfileApproval $d $h
    $s = Get-DesignState $d $h
    $j = ConvertTo-Json -InputObject $s -Depth 4
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal '.enesi/tmp/egm' $s.ClaudeMdLine 'line'; Assert-True $s.GitIgnoreOk 'gitignore'
    Assert-Equal 'egm_lite_checklist.md' (@($s.EgmFiles) -join ',') 'egm'
    Assert-Equal 'design_draft.md,zoom_out_report.md' ((@($s.RootEgmFiles) | Sort-Object) -join ',') 'root egm'
    Assert-Equal 'docs/piani/2026-12-16-somma.md|PROJ-7,docs/piani/2026-12-01-old.md|' ((@($s.Plans) | ForEach-Object { "$($_.Path)|$($_.Ticket)" }) -join ',') 'plans newest first'
    Assert-True $s.ProfileApproved 'approved'
    Assert-True ($j -match '"EgmFiles":\s*\[') 'egm array in json'
}
Test-Case 'design: links are reported and never followed' {
    $out = Join-Path ([IO.Path]::GetTempPath()) ("enesi out " + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path (Join-Path $out 'piani'), (Join-Path $out 'egm') | Out-Null
    Set-Content (Join-Path $out 'piani/2026-12-16-x.md') 'Ticket: PROJ-7'; Set-Content (Join-Path $out 'egm/design_draft.md') 'd'
    $d = New-Site @{ 'index.php' = 'x' }; New-Item -ItemType Directory -Force -Path (Join-Path $d '.enesi/tmp') | Out-Null
    $ok = (Get-DsLink (Join-Path $d 'docs') $out) -and (Get-DsLink (Join-Path $d '.enesi/tmp/egm') (Join-Path $out 'egm'))
    $s = $null; if ($ok) { $s = Get-DesignState $d (New-Home) }
    foreach ($p in @((Join-Path $d 'docs'), (Join-Path $d '.enesi/tmp/egm'))) { $i = Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue; if ($i) { $i.Delete() } }
    Remove-Item -Recurse -Force $d, $out
    if (-not $ok) { Write-Host 'SKIP design links: cannot create symbolic links'; return }
    Assert-Equal 'docs,.enesi/tmp/egm' ((@($s.Links) | Sort-Object -Descending) -join ',') 'links'
    Assert-Equal 0 @($s.Plans).Count 'plans not read'; Assert-Equal 0 @($s.EgmFiles).Count 'egm not read'
}
Test-Case 'Get-DesignState: symlinked piano_bozza.md is reported in Links' {
    $out = Join-Path ([IO.Path]::GetTempPath()) ('ds-' + [guid]::NewGuid().ToString('N')); New-Item -ItemType Directory -Force -Path $out | Out-Null
    Set-Content (Join-Path $out 'x.md') 'x'
    $d = New-Site @{ 'index.php' = 'x' }; New-Item -ItemType Directory -Force -Path (Join-Path $d '.enesi/tmp/egm') | Out-Null
    $ok = Get-DsLink (Join-Path $d '.enesi/tmp/egm/piano_bozza.md') (Join-Path $out 'x.md')
    $s = $null; if ($ok) { $s = Get-DesignState $d (New-Home) }
    Remove-Item -Recurse -Force $d, $out
    if (-not $ok) { Write-Host 'SKIP draft link: cannot create symbolic links'; return }
    Assert-True (@($s.Links) -ccontains '.enesi/tmp/egm/piano_bozza.md') 'draft link'
}
Test-Case 'check.ps1 Design: JSON on stdout, exit 0, non-ASCII names kept' {
    $d = New-Site @{ 'index.php' = 'x' }; $h = New-Home
    $n = 'docs/piani/2026-12-16-modifica ' + [char]0xE8 + '.md'
    New-Item -ItemType Directory -Force -Path (Join-Path $d 'docs/piani') | Out-Null; [IO.File]::WriteAllText((Join-Path $d $n), "Ticket: nessuno`n")
    $r = Invoke-ModeChild 'Design' '' $d $h
    Remove-Item -Recurse -Force $d, $h
    Assert-Equal 0 $r.ExitCode 'exit'; $o = $r.Stdout | ConvertFrom-Json
    Assert-Equal $n $o.Plans[0].Path 'path'; Assert-Equal 'nessuno' $o.Plans[0].Ticket 'ticket'
}
Test-Case 'design: plans_dir from the profile, PlansDir and HtaccessOk' {
    $prof = '{"schema":1,"stack":"master-laravel","root_app":"private","plans_dir":"private/docs/piani","verify":{},"onboarded_with":"x"}'
    $d = New-Site @{ '.enesi/progetto.json' = $prof; 'private/docs/piani/2026-12-16-a.md' = "Ticket: PROJ-7`n"; 'docs/piani/2026-12-17-b.md' = "Ticket: PROJ-8`n"
        '.enesi/.htaccess' = "# x`n<IfModule mod_authz_core.c>`n  Require all denied`n</IfModule>`n" }
    $s = Get-DesignState $d (New-Home)
    $j = ConvertTo-Json -InputObject $s -Depth 4
    Remove-Item -Recurse -Force $d
    Assert-Equal 'private/docs/piani' $s.PlansDir 'plans dir'; Assert-True $s.HtaccessOk 'htaccess'; Assert-True ($s.ProfileValid -eq $true) 'profile valid'
    Assert-Equal 'private/docs/piani/2026-12-16-a.md|PROJ-7' ((@($s.Plans) | ForEach-Object { "$($_.Path)|$($_.Ticket)" }) -join ',') 'plans'
    Assert-True ($j -match '"PlansDir":\s*"private/docs/piani"') 'json'
}
Test-Case 'design: no or invalid profile -> docs/piani; htaccess without the rule is not ok' {
    $d = New-Site @{ '.enesi/progetto.json' = '{"schema":1,"stack":"other","root_app":".","plans_dir":"../x","verify":{},"onboarded_with":"x"}'; 'docs/piani/2026-12-16-a.md' = 'x'; '.enesi/.htaccess' = "Deny from all`n" }
    $s = Get-DesignState $d (New-Home); Remove-Item -Recurse -Force $d
    Assert-Equal 'docs/piani' $s.PlansDir 'default'; Assert-Equal 1 @($s.Plans).Count 'plans'; Assert-True (-not $s.HtaccessOk) 'htaccess'
    Assert-True ($s.ProfileValid -eq $false) 'profile not valid'
    $d = New-Site @{ 'index.php' = 'x' }; $s = Get-DesignState $d (New-Home); Remove-Item -Recurse -Force $d
    Assert-True ($s.ProfileValid -eq $false) 'no profile'
}
Test-Case 'design: a link on a segment of plans_dir is reported, plans not read' {
    $prof = '{"schema":1,"stack":"master-legacy","root_app":".","plans_dir":"private/docs/piani","verify":{},"onboarded_with":"x"}'
    $out = Join-Path ([IO.Path]::GetTempPath()) ("enesi out " + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path (Join-Path $out 'piani') | Out-Null; Set-Content (Join-Path $out 'piani/2026-12-16-x.md') 'Ticket: PROJ-7'
    $d = New-Site @{ '.enesi/progetto.json' = $prof }; New-Item -ItemType Directory -Force -Path (Join-Path $d 'private') | Out-Null
    $ok = Get-DsLink (Join-Path $d 'private/docs') $out
    $s = $null; if ($ok) { $s = Get-DesignState $d (New-Home) }
    $i = Get-Item -LiteralPath (Join-Path $d 'private/docs') -Force -ErrorAction SilentlyContinue; if ($i) { $i.Delete() }
    Remove-Item -Recurse -Force $d, $out
    if (-not $ok) { Write-Host 'SKIP design links: cannot create symbolic links'; return }
    Assert-Equal 'private/docs' (@($s.Links) -join ',') 'links'; Assert-Equal 0 @($s.Plans).Count 'plans not read'
}
Test-Case 'design: plans_dir .enesi/piani (master-legacy) is listed, no link reported' {
    $prof = '{"schema":1,"stack":"master-legacy","root_app":".","plans_dir":".enesi/piani","verify":{},"onboarded_with":"x"}'
    $d = New-Site @{ '.enesi/progetto.json' = $prof; '.enesi/piani/2026-12-16-a.md' = "Ticket: nessuno`n" }
    $s = Get-DesignState $d (New-Home); Remove-Item -Recurse -Force $d
    Assert-Equal 0 @(Test-EnesiProfile ($prof | ConvertFrom-Json)).Count 'valid'
    Assert-Equal '.enesi/piani' $s.PlansDir 'plans dir'; Assert-Equal 0 @($s.Links).Count 'links'
    Assert-Equal '.enesi/piani/2026-12-16-a.md' (@($s.Plans) | ForEach-Object { $_.Path }) 'plans'
}
