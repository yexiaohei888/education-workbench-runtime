param(
  [ValidateSet('win32-x64')][string]$Platform = 'win32-x64',
  [string]$Version = '1.0.0',
  [string]$OutputDirectory = 'dist/figure-runtime'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$stage = Join-Path $root ('.runtime-stage-' + $Platform)
$archiveDirectory = Join-Path $root $OutputDirectory
$archive = Join-Path $archiveDirectory "academic-figures-$Platform-$Version.zip"
$engine = Join-Path $stage 'academic-figures'

if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item $stage -ItemType Directory -Force | Out-Null
New-Item $archiveDirectory -ItemType Directory -Force | Out-Null

uv python install 3.12.4 --install-dir (Join-Path $stage 'python-source') --no-bin
$installed = Get-ChildItem (Join-Path $stage 'python-source') -Directory | Where-Object { $_.Name -match '^cpython-3\.12\.4-' -and !$_.LinkType } | Select-Object -First 1
if (!$installed) { throw 'uv did not install a portable Python runtime.' }
Get-ChildItem $installed.FullName -Force | Move-Item -Destination $stage -Force
Remove-Item (Join-Path $stage 'python-source') -Recurse -Force
$python = Join-Path $stage 'python.exe'
uv pip install --python $python --break-system-packages --no-cache -r (Join-Path $root 'academic-figures-runtime/requirements-runtime.lock')
if ($LASTEXITCODE -ne 0) { throw 'Python plotting dependency installation failed.' }

New-Item $engine -ItemType Directory -Force | Out-Null
Copy-Item (Join-Path $root 'academic-figures-runtime/scripts') $engine -Recurse -Force
Copy-Item (Join-Path $root 'academic-figures-runtime/templates') $engine -Recurse -Force
Copy-Item (Join-Path $root 'academic-figures-runtime/NOTICE.txt') $engine -Force
$demo = Join-Path $stage 'smoke-test-data.json'
'{"labels":["\u8bed\u6587","\u6570\u5b66"],"series":{"\u6d4b\u8bd5":[85,92]}}' | Set-Content $demo -Encoding ASCII
& $python (Join-Path $engine 'scripts/gen_figure.py') -t bar -d $demo -o (Join-Path $stage 'smoke-test.png') --cjk
if ($LASTEXITCODE -ne 0) { throw 'Runtime smoke test failed.' }
Remove-Item (Join-Path $stage 'smoke-test.png'), $demo -Force
Compress-Archive -Path (Join-Path $stage '*') -DestinationPath $archive -Force
$hash = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
"$archive`n$hash" | Set-Content (Join-Path (Split-Path $archive) "$([IO.Path]::GetFileNameWithoutExtension($archive)).sha256") -Encoding ASCII
Write-Output "Built $archive"
Write-Output "SHA256 $hash"
