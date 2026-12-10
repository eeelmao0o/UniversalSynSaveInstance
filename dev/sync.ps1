# Copies the edited saveinstance.luau into your executor's workspace folder.
# Usage: .\dev\sync.ps1 -Workspace "C:\path\to\executor\workspace" [-ClearCache]
param(
    [Parameter(Mandatory = $true)][string]$Workspace,
    [switch]$ClearCache  # deletes ussi_cache (stored GHP test results that can keep blocking reads)
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$target = Join-Path $Workspace 'ussi_dev'

if (-not (Test-Path $Workspace)) { throw "Workspace folder not found: $Workspace" }
New-Item -ItemType Directory -Force $target | Out-Null
Copy-Item (Join-Path $repo 'saveinstance.luau') (Join-Path $target 'saveinstance.luau') -Force
Copy-Item (Join-Path $PSScriptRoot 'loader_local.luau') (Join-Path $target 'loader_local.luau') -Force
Copy-Item (Join-Path $PSScriptRoot 'asset_report.luau') (Join-Path $target 'asset_report.luau') -Force
Copy-Item (Join-Path $repo 'menu.luau') (Join-Path $target 'menu.luau') -Force
Write-Host "Copied to $target"

if ($ClearCache) {
    $cache = Join-Path $Workspace 'ussi_cache'
    if (Test-Path $cache) {
        Remove-Item -Recurse -Force $cache -Confirm:$false
        Write-Host "Removed $cache"
    }
}
