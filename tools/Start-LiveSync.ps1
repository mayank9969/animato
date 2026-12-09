param([string]$RojoPath = 'rojo')
$ErrorActionPreference = 'Stop'
$gameRoot = Join-Path (Split-Path $PSScriptRoot -Parent) 'Ragdoll-Crash-Lab'
if (-not (Test-Path -LiteralPath (Join-Path $gameRoot 'default.project.json'))) { throw 'Game project not found beside tools directory.' }
Push-Location -LiteralPath $gameRoot
try { & $RojoPath serve default.project.json --address 127.0.0.1 --port 34872; if ($LASTEXITCODE -ne 0) { throw 'Rojo server stopped with an error. Check whether another server already uses port 34872.' } }
finally { Pop-Location }
