# Runs an addon of this monorepo in wow-ui-sim (https://github.com/Osso/wow-ui-sim): Blizzard's real WoW Forever UI,
# read from the local game install, plus the addon from the working copy (junction, no copy), without the game client.
# Catches load errors, TOC order, FrameXML/template/API misuse and layout. It does NOT emulate the server: guild sync,
# whisper delivery, realm/name forms and real API values still need the game (see .claude/skills/feature-workflow).
#
# Usage (from the repo root):
#   powershell -File tools/wow-sim.ps1 -Addon professionshare                 # errors: load + open the window, list Lua errors (exit 1 if the addon has any)
#   powershell -File tools/wow-sim.ps1 -Addon professionshare -Mode shot      # also writes a screenshot (.webp), prints its path
#   powershell -File tools/wow-sim.ps1 -Addon professionshare -Mode gui       # opens the simulator window (type /reload there after edits)
#   ... -Lua path\to\extra.lua                                                # extra Lua run after startup (fake data, open a tab, ...)
#   ... -NoOpen                                                               # do not run the addon's slash command
#   ... -Delay 3000                                                           # ms before the screenshot (default 500; fades need ~3000)
# First run downloads the simulator (~80 MB) and extracts Blizzard's UI from the game (~5 min); later runs take ~15 s.
param(
    [Parameter(Mandatory = $true)][string]$Addon,
    [ValidateSet("errors", "shot", "gui")][string]$Mode = "errors",
    [string]$Lua,
    [switch]$NoOpen,
    [int]$Delay = 500,
    [string]$SimDir = $(if ($env:WOW_UI_SIM_DIR) { $env:WOW_UI_SIM_DIR } else { Join-Path $env:LOCALAPPDATA "wow-ui-sim" }),
    [string]$SimVersion = "v0.1.41"
)
$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$addonDir = Join-Path $repo $Addon
if (-not (Test-Path $addonDir)) { throw "addon folder not found: $addonDir" }
$toc = Get-ChildItem $addonDir -Filter *.toc | Where-Object { $_.BaseName -notmatch "-Dev$" } | Select-Object -First 1
if (-not $toc) { throw "no TOC in $addonDir" }
$addonName = $toc.BaseName

# simulator binaries (pinned release, Forever build)
$binDir = Join-Path $SimDir "$SimVersion\wow-ui-sim-$SimVersion-forever-windows-x86_64"
$exe = Join-Path $binDir "wow-sim.exe"
if (-not (Test-Path $exe)) {
    New-Item -ItemType Directory -Force (Join-Path $SimDir $SimVersion) | Out-Null
    $zip = Join-Path $SimDir "wow-ui-sim-$SimVersion.zip"
    $url = "https://github.com/Osso/wow-ui-sim/releases/download/$SimVersion/wow-ui-sim-$SimVersion-forever-windows-x86_64.zip"
    Write-Host "downloading $url"
    Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
    Expand-Archive -Path $zip -DestinationPath (Join-Path $SimDir $SimVersion) -Force
    Remove-Item $zip
}

# isolated addon root: only this addon (a junction to the working copy), own SavedVariables
$addonsRoot = Join-Path $SimDir "addons-$Addon"
$link = Join-Path $addonsRoot $addonName
New-Item -ItemType Directory -Force $addonsRoot | Out-Null
if (-not (Test-Path $link)) { New-Item -ItemType Junction -Path $link -Target $addonDir | Out-Null }
$wtf = Join-Path $SimDir "wtf-$Addon"
New-Item -ItemType Directory -Force $wtf | Out-Null

# startup Lua: open the addon's window through its slash command (LibGuildSync registers SlashCmdList[NAME:upper()])
$startup = Join-Path $SimDir "startup-$Addon.lua"
$lines = @("print('sim: $addonName loaded', C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded('$addonName'))")
if (-not $NoOpen) {
    $key = $addonName.ToUpper()
    $lines += "if SlashCmdList and SlashCmdList['$key'] then local ok, err = pcall(SlashCmdList['$key'], '') print('sim: open', ok, err) else print('sim: no slash command $key') end"
}
if ($Lua) { $lines += (Get-Content -Raw (Resolve-Path $Lua)) }
Set-Content -Path $startup -Value ($lines -join "`n") -Encoding ascii

# the installed game is usually a newer build than the release pins; without this flag the sim refuses to start
$common = @("--allow-ui-version-mismatch", "--addons-path", $addonsRoot, "--session-wtf-path", $wtf, "--exec-lua", "@$startup")

if ($Mode -eq "gui") {
    Start-Process -FilePath $exe -WorkingDirectory $binDir -ArgumentList ($common | ForEach-Object { if ($_ -match " ") { "`"$_`"" } else { $_ } })
    Write-Host "wow-ui-sim window started with $addonName (type /reload in its chat after editing files)"
    exit 0
}

$ErrorActionPreference = "Continue"   # PS 5.1 turns native stderr lines into errors under "Stop"
$errLog = Join-Path $SimDir "last-$Addon.log"
if ($Mode -eq "shot") {
    $shot = Join-Path $SimDir "$Addon.webp"   # the simulator always writes WebP
    Push-Location $binDir
    & $exe @common --delay $Delay screenshot -o $shot 2> $errLog | Out-Null
    Pop-Location
    Write-Host "screenshot: $shot"
}
$json = Join-Path $SimDir "last-$Addon-errors.json"
Push-Location $binDir
& $exe @common --delay 500 lua-errors 2> $errLog | Set-Content -Path $json -Encoding utf8
Pop-Location
$errors = @()
$raw = Get-Content -Raw $json
if ($raw -and $raw.Trim().StartsWith("[")) { $errors = @($raw | ConvertFrom-Json) }
$own = @($errors | Where-Object { $_.message -match "AddOns/$addonName/" -or $_.message -match "AddOns\\$addonName\\" })
$other = $errors.Count - $own.Count
Write-Host ("sim: {0} Lua error(s) in {1}, {2} elsewhere (Blizzard_SocialToast is known simulator noise). Full list: {3}" -f $own.Count, $addonName, $other, $json)
foreach ($entry in $own) { Write-Host ("--- x{0}`n{1}" -f $entry.count, $entry.message) }
if ($own.Count -gt 0) { exit 1 }
exit 0
