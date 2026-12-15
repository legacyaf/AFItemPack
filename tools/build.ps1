# Rebuilds the Jerrycan Hauler, cape and vest pack models and packs AFItemPack.pbo into @AFItemPack\Addons.
# Close any DayZ that has this mod loaded first: it keeps the PBO locked.
#   powershell -ExecutionPolicy Bypass -File tools\build.ps1            (models + pack)
#   powershell -ExecutionPolicy Bypass -File tools\build.ps1 -PackOnly  (config/script changes only)
#
# The Command Post (AFItemPack\Structures) is NOT released yet: it is left out of the PBO, and the
# build stops if it ends up inside anyway. For offline testing of the building only:
#   powershell -ExecutionPolicy Bypass -File tools\build.ps1 -IncludeCommandPost
# A build made with -IncludeCommandPost is left unsigned and marked TEST_BUILD_NOT_FOR_RELEASE;
# never publish it. tools\release.ps1 always rebuilds without it and checks the PBO again.
param([switch]$PackOnly, [switch]$IncludeCommandPost)

$ErrorActionPreference = 'Stop'
$repo      = Split-Path $PSScriptRoot -Parent
$workdrive = 'C:\DayZWorkdrive'
$tools     = 'C:\Program Files (x86)\Steam\steamapps\common\DayZ Tools'
$blender   = 'C:\Program Files\Blender Foundation\Blender 5.3\blender.exe'
$temp      = Join-Path $env:TEMP 'AFItemPack_build'

$pbo = Join-Path $repo '@AFItemPack\Addons\AFItemPack.pbo'
if (Test-Path $pbo) {
    try { $lock = [IO.File]::Open($pbo, 'Open', 'ReadWrite', 'None'); $lock.Close() }
    catch { throw 'AFItemPack.pbo is in use; close the DayZ that has the mod loaded first.' }
}
if (-not (Test-Path 'P:\')) { subst P: $workdrive }
if (-not (Test-Path 'P:\AFItemPack\JerrycanHauler\config.cpp')) { throw 'P:\AFItemPack is missing (it should be a link to the repo folder).' }

if (-not $PackOnly) {
    $models = @('build_hauler_p3d.py', 'build_cape_p3d.py', 'build_vestpack_p3d.py')
    if ($IncludeCommandPost) { $models += 'build_commandpost_p3d.py' }
    foreach ($script in $models) {
        & $blender -b --python (Join-Path $PSScriptRoot $script) -- $repo 2>&1 |
            Select-String -Pattern 'EXPORTED|Error|Traceback|Exception' | ForEach-Object Line
        if ($LASTEXITCODE -ne 0) { throw "Blender exited with code $LASTEXITCODE" }
    }
    # The vest pack must never intersect the cape: test the two built models against each other.
    $check = & $blender -b --python (Join-Path $PSScriptRoot 'check_cape_clearance.py') -- $repo 2>&1 | Select-String -Pattern '^CLEAR|^OVERLAP'
    $check | ForEach-Object Line
    if (-not $check -or ($check | Where-Object { $_.Line -match '^OVERLAP' })) { throw 'The vest pack intersects the cape (or the check did not run).' }
    # The cape's and vest pack's textures are written as PNG by their build scripts.
    Get-ChildItem (Join-Path $repo 'AFItemPack\Cape\data'), (Join-Path $repo 'AFItemPack\VestPack\data') -Filter '*.png' | ForEach-Object {
        & (Join-Path $tools 'Bin\ImageToPAA\ImageToPAA.exe') $_.FullName ($_.FullName -replace '\.png$', '.paa') | Out-Null
        if (-not (Test-Path ($_.FullName -replace '\.png$', '.paa'))) { throw "ImageToPAA failed on $($_.Name)" }
    }
}

New-Item -ItemType Directory -Force $temp, (Join-Path $repo '@AFItemPack\Addons') | Out-Null
$log = Join-Path $temp 'addonbuilder.log'
$abArgs = @(
    'P:\AFItemPack', "`"$(Join-Path $repo '@AFItemPack\Addons')`"", '-clear', '-prefix=AFItemPack', '-project=P:\',
    "-temp=`"$temp`"", "-include=`"$(Join-Path $PSScriptRoot 'addonbuilder_include.txt')`"", "-toolsDirectory=`"$tools`""
)
if (-not $IncludeCommandPost) { $abArgs += "-exclude=`"$(Join-Path $PSScriptRoot 'addonbuilder_exclude.txt')`"" }
$p = Start-Process (Join-Path $tools 'Bin\AddonBuilder\AddonBuilder.exe') -ArgumentList $abArgs -RedirectStandardOutput $log -NoNewWindow -PassThru -Wait
Get-Content $log | Select-String 'Build |ERROR' | ForEach-Object Line
if ($p.ExitCode -ne 0 -or -not (Select-String -Path $log -Pattern 'Build Successful' -Quiet)) { throw "Addon Builder failed; see $log" }

# The unreleased Command Post must not be inside a normal build: the PBO's own file list is read.
. (Join-Path $PSScriptRoot 'pbo_entries.ps1')
$entries = Get-PboEntries $pbo
$postFiles = @($entries | Where-Object { $_ -like 'Structures\*' -or $_ -like '*CommandPost*' })
if ($postFiles.Count -gt 0 -and -not $IncludeCommandPost) {
    Remove-Item $pbo -Force
    throw 'The Command Post ended up inside AFItemPack.pbo (tools\addonbuilder_exclude.txt did not keep it out). The PBO was deleted; nothing to publish.'
}
if (-not $IncludeCommandPost) { Write-Host "Checked: the Command Post is not in the PBO ($($entries.Count) files)." }

# Server files and mod.cpp come from the repo (server\), so the mod folder always matches GitHub.
$serverFiles = Join-Path $repo '@AFItemPack\ServerFiles'
New-Item -ItemType Directory -Force $serverFiles | Out-Null
Copy-Item (Join-Path $repo 'server\types_snippet.xml') (Join-Path $serverFiles 'af_itempack_types.xml') -Force
Copy-Item (Join-Path $repo 'server\README.txt') (Join-Path $serverFiles 'README.txt') -Force
Copy-Item (Join-Path $repo 'server\mod.cpp') (Join-Path $repo '@AFItemPack\mod.cpp') -Force

# Re-sign: a rebuilt PBO no longer matches its old signature. The private key stays in
# keys\ (not in git); without it the stale signature is removed and the PBO is left unsigned.
$addons = Join-Path $repo '@AFItemPack\Addons'
$key    = Join-Path $repo 'keys\AFItemPack.biprivatekey'
$marker = Join-Path $repo '@AFItemPack\TEST_BUILD_NOT_FOR_RELEASE.txt'
Get-ChildItem $addons -Filter '*.bisign' | Remove-Item -Confirm:$false
if ($IncludeCommandPost) {
    # A test build is never signed, so no server would accept it even if it were uploaded.
    Set-Content $marker 'Built with -IncludeCommandPost for offline tests. Unsigned. Do not publish: run tools\build.ps1 without the switch, or tools\release.ps1.'
    Write-Warning 'Built WITH the unreleased Command Post and NOT signed: offline tests only, never publish this folder.'
} elseif (Test-Path $key) {
    if (Test-Path $marker) { Remove-Item $marker -Force }
    & (Join-Path $tools 'Bin\DsUtils\DSSignFile.exe') $key (Join-Path $addons 'AFItemPack.pbo')
    if ($LASTEXITCODE -ne 0) { throw 'Signing failed.' }
    New-Item -ItemType Directory -Force (Join-Path $repo '@AFItemPack\Keys') | Out-Null
    Copy-Item (Join-Path $repo 'keys\AFItemPack.bikey') (Join-Path $repo '@AFItemPack\Keys\') -Force
} else { Write-Warning 'keys\AFItemPack.biprivatekey not found; the PBO is unsigned.' }
Get-ChildItem $addons | Select-Object Name, Length, LastWriteTime
