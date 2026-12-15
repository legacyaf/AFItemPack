# Gets a Workshop release of AF Item Pack ready, and stops before anything unchecked can be published.
# Run it before every upload to the Workshop:
#   powershell -ExecutionPolicy Bypass -File tools\release.ps1
#
# It checks git (on main, nothing uncommitted, nothing new on GitHub), the version and its change
# notes, builds the mod (without the unreleased Command Post), checks the PBO is signed, and
# reminds you of the offline test. It never publishes by itself.
#
#   -SkipGitCheck   build from another branch or uncommitted changes, to try something out.
#                   Not for a real release: what you publish would not match GitHub.
param([switch]$SkipGitCheck)
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
Set-Location $repo

function Stop-Release($why) {
    Write-Host ''
    Write-Host "RELEASE STOPPED: $why" -ForegroundColor Red
    Write-Host 'Nothing is ready to publish. Fix the above and run tools\release.ps1 again.' -ForegroundColor Red
    exit 1
}
function Step($text) { Write-Host ''; Write-Host "== $text" -ForegroundColor Cyan }

# 1. Git: publish only what is on GitHub's main.
Step 'Checking git'
if ($SkipGitCheck) {
    Write-Host 'Skipped (-SkipGitCheck): do not publish this build as a release.' -ForegroundColor Yellow
} else {
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Stop-Release 'git is not installed (winget install --id Git.Git -e).' }
    $branch = (git rev-parse --abbrev-ref HEAD).Trim()
    if ($branch -ne 'main') { Stop-Release "you are on branch '$branch', not main. Run: git checkout main; git pull" }
    $dirty = @(git status --porcelain -- AFItemPack tools server workshop testmission)
    if ($dirty.Count -gt 0) { Stop-Release ("there are uncommitted changes:`n" + ($dirty -join "`n")) }
    git fetch -q origin main
    if ($LASTEXITCODE -ne 0) { Stop-Release 'could not reach GitHub to check for new commits.' }
    $behind = [int](git rev-list --count HEAD..origin/main).Trim()
    if ($behind -gt 0) { Stop-Release "GitHub has $behind newer commit(s) on main. Run: git pull" }
    $ahead = [int](git rev-list --count origin/main..HEAD).Trim()
    if ($ahead -gt 0) { Stop-Release "$ahead local commit(s) are not on GitHub yet. Push them (git push) so the release matches GitHub." }
    Write-Host "On main, clean, up to date ($((git rev-parse --short HEAD).Trim()))."
}

# 2. Version and change notes: config.cpp (CfgMods) and server\mod.cpp must agree.
Step 'Checking the version'
$cfg = Get-Content (Join-Path $repo 'AFItemPack\JerrycanHauler\config.cpp') -Raw
if ($cfg -notmatch 'version\s*=\s*"([^"]+)"') { Stop-Release 'no version found in AFItemPack\JerrycanHauler\config.cpp (CfgMods).' }
$version = $Matches[1]
$modCpp = Get-Content (Join-Path $repo 'server\mod.cpp') -Raw
if ($modCpp -notmatch 'version\s*=\s*"([^"]+)"' -or $Matches[1] -ne $version) { Stop-Release "server\mod.cpp does not say version ${version}. Set both to the same version." }
$notes = Join-Path $repo "workshop\changenotes_${version}.txt"
if (-not (Test-Path $notes)) { Stop-Release "there are no change notes for ${version}: create workshop\changenotes_${version}.txt" }
Write-Host "Version ${version}, change notes found."

# 3. Build (never with the Command Post: build.ps1 stops if it ends up in the PBO).
Step 'Building'
$started = Get-Date
try { & (Join-Path $PSScriptRoot 'build.ps1') } catch { Stop-Release "the build failed: $($_.Exception.Message)" }
$pbo = Join-Path $repo '@AFItemPack\Addons\AFItemPack.pbo'
if (-not (Test-Path $pbo) -or (Get-Item $pbo).LastWriteTime -lt $started) { Stop-Release 'the build did not write a new AFItemPack.pbo.' }
if (-not (Get-ChildItem (Split-Path $pbo) -Filter '*.bisign')) { Stop-Release 'the PBO is not signed (keys\AFItemPack.biprivatekey missing?). Servers would reject it.' }
if (Test-Path (Join-Path $repo '@AFItemPack\TEST_BUILD_NOT_FOR_RELEASE.txt')) { Stop-Release 'the mod folder is marked as a test build.' }
# Check the PBO's own file list: no Command Post, and every released item is inside.
. (Join-Path $PSScriptRoot 'pbo_entries.ps1')
$entries = Get-PboEntries $pbo
$post = @($entries | Where-Object { $_ -like 'Structures\*' -or $_ -like '*CommandPost*' })
if ($post.Count -gt 0) { Stop-Release ("the unreleased Command Post is inside the PBO:`n" + ($post -join "`n")) }
foreach ($needed in 'JerrycanHauler\config.bin', 'Cape\config.bin', 'VestPack\config.bin', 'JerrycanHauler\scripts\4_World\AF_JerrycanHauler.c') {
    if (-not ($entries -contains $needed)) { Stop-Release "the PBO is missing $needed (the exclude list may be too wide)." }
}
Write-Host "PBO checked: $($entries.Count) files, no Command Post, all released items present."

# 4. Offline test: there is no automatic runner yet, so it is a manual step.
Step 'Offline test'
Write-Host 'Run testmission\run_test.bat, put on the Jerrycan Hauler, the Field Cape and the Field Vest Pack,'
Write-Host 'and check the script log has no errors. Answer y when done.'
$answer = Read-Host 'Offline test passed? (y/n)'
if ($answer -ne 'y') { Stop-Release 'the offline test was not confirmed.' }

# 5. Ready.
$content = Join-Path $repo '@AFItemPack'
try { Get-Content $notes -Raw | Set-Clipboard; $copied = ' (copied to the clipboard)' } catch { $copied = '' }
Write-Host ''
Write-Host "READY TO PUBLISH AF Item Pack ${version}" -ForegroundColor Green
Write-Host "  DayZ Tools Publisher > update the existing AF Item Pack item (3842419907)"
Write-Host "  Mod content address:  $content"
Write-Host "  Change notes:         $notes$copied"
exit 0
