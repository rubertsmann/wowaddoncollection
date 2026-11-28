<#
.SYNOPSIS
  Finds original-game model files (FileDataID below 210000, the ones WoW Forever ships) in the community listfile.
.EXAMPLE
  powershell -File .claude/skills/guildgames-prop-models/scripts/find-model.ps1 bench
  powershell -File .claude/skills/guildgames-prop-models/scripts/find-model.ps1 "forcefield|lightning" -All
#>
param(
    [Parameter(Mandatory = $true, Position = 0)][string]$Pattern,   # regex, matched against the path (case-insensitive)
    [int]$MaxId = 210000,                                           # ids above are newer than the original game
    [switch]$All,                                                   # every match, not only .m2 / .wmo models
    [switch]$Expansions,                                            # also world/expansion0* paths (later expansions)
    [switch]$Refresh                                                # download the listfile again
)
$ErrorActionPreference = "Stop"
$cacheDir = Join-Path $env:LOCALAPPDATA "wowaddons"
$cache = Join-Path $cacheDir "community-listfile.csv"
if ($Refresh -or -not (Test-Path $cache)) {
    New-Item -ItemType Directory -Force $cacheDir | Out-Null
    $url = "https://github.com/wowdev/wow-listfile/releases/latest/download/community-listfile.csv"
    Write-Host "downloading the listfile to $cache ..."
    Invoke-WebRequest -Uri $url -OutFile $cache -UseBasicParsing
}
$found = 0
foreach ($line in [System.IO.File]::ReadLines($cache)) {
    $cut = $line.IndexOf(';')
    if ($cut -lt 1) { continue }
    $id = [int]$line.Substring(0, $cut)
    if ($id -ge $MaxId) { continue }
    $path = $line.Substring($cut + 1)
    if (-not $All -and $path -notmatch '\.(m2|wmo)$') { continue }
    if (-not $Expansions -and $path -match '/expansion0') { continue }
    if ($path -match $Pattern) { "{0,7}  {1}" -f $id, $path; $found++ }
}
Write-Host "$found match(es) below id $MaxId"
