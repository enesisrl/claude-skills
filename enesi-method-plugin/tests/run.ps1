# Minimal test runner, PowerShell 5.1 compatible. Exit 1 if any test fails.
$ErrorActionPreference = 'Stop'
$script:Failed = 0
$script:Passed = 0

function Assert-Equal($expected, $actual, [string]$label) {
    if ("$expected" -cne "$actual") { throw "$label : expected [$expected] but got [$actual]" }
}
function Assert-True([bool]$cond, [string]$label) {
    if (-not $cond) { throw "$label : expected true" }
}
function Test-Case([string]$name, [scriptblock]$body) {
    try { & $body; $script:Passed++; Write-Host "PASS $name" }
    catch { $script:Failed++; Write-Host "FAIL $name -- $($_.Exception.Message)" }
}

$root = Split-Path -Parent $PSScriptRoot
. (Join-Path $root 'scripts/lib.ps1')   # missing functions then fail inside tests (RED)
Get-ChildItem -Path $PSScriptRoot -Filter '*.tests.ps1' | Sort-Object Name | ForEach-Object { . $_.FullName }

Write-Host "Passed: $($script:Passed)  Failed: $($script:Failed)"
if ($script:Failed -gt 0) { exit 1 }
exit 0
