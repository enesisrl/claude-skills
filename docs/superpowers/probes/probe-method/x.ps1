$d = $env:TEMP; if (-not $d) { $d = $env:TMPDIR }; if (-not $d) { $d = '/tmp' }
Add-Content (Join-Path $d 'probe-method.log') 'ROOT OK (x.ps1 partito)'
