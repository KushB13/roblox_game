# Builds Starwright, imports its art, plays the in-game self-test and prints the result.
#   Right-click > Run with PowerShell, or:  powershell -ExecutionPolicy Bypass -File BuildAndTest.ps1
#   -Engine "D:\UE_5.8" picks an engine by hand.  -Play opens the game afterwards.
param([string]$Engine = "", [switch]$Play)
$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$project = Join-Path $root "Starwright.uproject"

if (-not $Engine) {
    $want = (Get-Content $project -Raw | ConvertFrom-Json).EngineAssociation
    $key = "HKLM:\SOFTWARE\EpicGames\Unreal Engine"
    $found = @()
    if (Test-Path $key) {
        $found = Get-ChildItem $key | ForEach-Object {
            [pscustomobject]@{ Version = $_.PSChildName; Path = $_.GetValue("InstalledDirectory") }
        } | Where-Object { $_.Path -and (Test-Path $_.Path) }
    }
    $pick = $found | Where-Object { $_.Version -eq $want } | Select-Object -First 1
    if (-not $pick) { $pick = $found | Where-Object { $_.Version -match '^5\.' } | Sort-Object { [version]$_.Version } -Descending | Select-Object -First 1 }
    if (-not $pick) { Write-Host "No Unreal Engine 5 found. Install it from the Epic Games Launcher, or pass -Engine <folder>." -ForegroundColor Red; exit 1 }
    if ($pick.Version -ne $want) { Write-Host "The project is set to $want; using $($pick.Version) instead." -ForegroundColor Yellow }
    $Engine = $pick.Path
}
$cmd = Join-Path $Engine "Engine\Binaries\Win64\UnrealEditor-Cmd.exe"
$logs = Join-Path $root "Saved\Logs"

# Let Claude reach the open editor: start Unreal's own MCP server with it (this file is per user and not in git).
$user = Join-Path $root "Saved\Config\WindowsEditor\EditorPerProjectUserSettings.ini"
if (-not (Test-Path $user) -or -not (Select-String -Path $user -Pattern "bAutoStartServer" -Quiet)) {
    New-Item -ItemType Directory -Force (Split-Path $user) | Out-Null
    Add-Content $user "`n[/Script/ModelContextProtocolEngine.ModelContextProtocolSettings]`nbAutoStartServer=True"
}

Write-Host "`n1/3  Compiling" -ForegroundColor Cyan
& (Join-Path $Engine "Engine\Build\BatchFiles\Build.bat") StarwrightEditor Win64 Development "-Project=$project" -WaitMutex
if ($LASTEXITCODE -ne 0) { Write-Host "BUILD FAIL" -ForegroundColor Red; exit 1 }
Write-Host "BUILD PASS" -ForegroundColor Green

Write-Host "`n2/3  Importing art" -ForegroundColor Cyan
$script = Join-Path $root "Content\Python\starwright_setup.py"
& $cmd $project "-ExecutePythonScript=$script" -unattended -nosplash -nop4 "-abslog=$logs\StarwrightImport.log" | Out-Null
$import = Select-String -Path (Join-Path $logs "StarwrightImport.log") -Pattern "IMPORT (PASS|FAIL)|LogPython: Error" -ErrorAction SilentlyContinue
if ($import) { $import | ForEach-Object { Write-Host $_.Line } } else { Write-Host "The import left no result; see Saved\Logs\StarwrightImport.log" -ForegroundColor Yellow }

Write-Host "`n3/3  Playing the self-test (about two minutes)" -ForegroundColor Cyan
& $cmd $project -game -SwSelfTest -nullrhi -nosound -unattended -nosplash "-abslog=$logs\StarwrightTest.log" | Out-Null
$failures = $LASTEXITCODE
$lines = Select-String -Path (Join-Path $logs "StarwrightTest.log") -Pattern "SELFTEST" -ErrorAction SilentlyContinue
$lines | ForEach-Object { Write-Host ($_.Line -replace '^.*SELFTEST', 'SELFTEST') -ForegroundColor $(if ($_.Line -match 'FAIL') { 'Red' } else { 'Green' }) }
if (-not ($lines | Where-Object { $_.Line -match 'SELFTEST done' })) { Write-Host "The self-test did not finish; see Saved\Logs\StarwrightTest.log" -ForegroundColor Red; $failures = 1 }

if ($Play) { Start-Process (Join-Path $Engine "Engine\Binaries\Win64\UnrealEditor.exe") -ArgumentList "`"$project`" -game -windowed -ResX=1600 -ResY=900" }
exit $failures
