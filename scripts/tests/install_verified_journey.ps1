#requires -Version 7.2
# Local builds only. No download, save migration or distribution.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9][a-z0-9_-]{2,80}$')][string]$CandidateId,
    [switch]$VerifyInstalled
)
$ErrorActionPreference='Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
. (Join-Path $PSScriptRoot 'journey_source_bank.ps1')
$baseline = & (Join-Path $PSScriptRoot 'check_journey_baseline.ps1') -ProjectRoot $root -PassThru
$folder = Join-Path $root "build/diagnostics/campaign-goal/$CandidateId"
$report = Get-Content -LiteralPath (Join-Path $folder 'package-report.json') -Raw -Encoding utf8 | ConvertFrom-Json -AsHashtable
if ($report.passed -ne $true -or $report.baseline.version -cne $baseline.version -or
    $report.exe_startup_actual_exit -ne 0 -or -not $report.source_bank.Count) {
    throw 'Missing or stale compiled package evidence. Re-run verify_endless_package.ps1 with a new candidate ID.'
}
foreach ($test in @('AutoAttackTest','JourneyOverdriveTest','JourneyBossTacticsTest','ChapterRewardRetryTest',
                      'B1WorldArtTest','B1BossPresentationTest','B1ShopPresentationTest','CampaignSixChapterCarryFlowTest',
                      'VerifyEndlessPackedResources','VerifyEndlessPackedViews','VerifyJourneyScreens','VerifyCombatReadability','VerifyBurnFlashPixels')) {
    $rows = @($report.results | Where-Object name -CEQ $test)
    if ($rows.Count -ne 1 -or $rows[0].actual_exit -ne 0 -or $rows[0].assertions -le 0 -or
        (Get-FileHash -LiteralPath (Join-Path $folder "$test.log")).Hash -ne $rows[0].log_sha256 -or
        (Get-FileHash -LiteralPath (Join-Path $folder "$test.gd")).Hash -ne $rows[0].fixture_sha256) {
        throw "Invalid PCK test receipt: $test"
    }
}
$current = Get-JourneySourceBank $root
foreach ($key in $current.Keys) {
    if ($current[$key] -cne $report.source_bank[$key]) { throw "Source changed after export: $key" }
}
if ($current.Count -ne $report.source_bank.Count) { throw 'Source files removed since export' }

function Assert-JourneyHash([string]$File, [string]$Expected) {
    if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Expected) {
        throw "File differs from verified package: $File"
    }
}
function Assert-JourneyZip([string]$File) {
    $zip = [IO.Compression.ZipFile]::OpenRead($File)
    try {
        if ($zip.Entries.Count -ne 2) { throw "Unexpected ZIP content: $File" }
        foreach ($ext in @('exe','pck')) {
            $entry = $zip.GetEntry("WastelandProtocol.$ext")
            if ($null -eq $entry) { throw "Missing $ext in $File" }
            $stream = $entry.Open()
            try {
                if ((Get-FileHash -InputStream $stream -Algorithm SHA256).Hash -ne $report["$($ext)_sha256"]) {
                    throw "Bad $ext in $File"
                }
            } finally { $stream.Dispose() }
        }
    } finally { $zip.Dispose() }
}
$source = @{}
foreach ($ext in @('exe','pck')) {
    $source[$ext] = Join-Path $root "build/playtest/$CandidateId/five-minute-overdrive.$ext"
    Assert-JourneyHash $source[$ext] $report["$($ext)_sha256"]
}
$destination = Join-Path $root 'build/windows'
$aliases = @('B1-Journey','B1')
function Assert-LocalBuilds {
    foreach ($alias in $aliases) {
        foreach ($ext in @('exe','pck')) {
            Assert-JourneyHash (Join-Path $destination "$alias/WastelandProtocol.$ext") $report["$($ext)_sha256"]
        }
        Assert-JourneyZip (Join-Path $destination "WastelandProtocol-$alias.zip")
    }
    $hash = (Get-FileHash -LiteralPath (Join-Path $destination 'WastelandProtocol-B1-Journey.zip')).Hash
    Assert-JourneyHash (Join-Path $destination 'WastelandProtocol-B1.zip') $hash
    Write-Output "JOURNEY LOCAL PAIRS PASS: $($baseline.version) PCK=$($report.pck_sha256) ZIP=$hash"
}
if ($VerifyInstalled) {
    Assert-LocalBuilds
    return
}

# Publish only the six conventional build files. Leave previews, other builds
# and saves alone. Stage and validate everything before replacing either pair.
foreach ($location in @('build','build/windows','build/windows/archive','build/windows/B1','build/windows/B1-Journey')) {
    $dir = Join-Path $root $location
    if ((Test-Path -LiteralPath $dir) -and ((Get-Item -LiteralPath $dir).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Refusing redirected build folder: $dir"
    }
}
$archive = Join-Path $destination ("archive/before-" + $CandidateId + '-' + [guid]::NewGuid().ToString('N').Substring(0,8))
$staged = Join-Path $archive 'pending'
$jobs = @()
foreach ($alias in $aliases) {
    foreach ($base in @($destination,$archive,$staged)) {
        [void][IO.Directory]::CreateDirectory((Join-Path $base $alias))
    }
    foreach ($ext in @('exe','pck')) {
        $rel = "$alias/WastelandProtocol.$ext"
        $copy = Join-Path $staged $rel
        [IO.File]::Copy($source[$ext],$copy)
        Assert-JourneyHash $copy $report["$($ext)_sha256"]
        $jobs += $rel
    }
    $name = "WastelandProtocol-$alias.zip"
    $zipPath = Join-Path $staged $name
    if ($alias -eq $aliases[0]) {
        [IO.Compression.ZipFile]::CreateFromDirectory((Join-Path $staged $alias),$zipPath)
    } else {
        [IO.File]::Copy((Join-Path $staged 'WastelandProtocol-B1-Journey.zip'),$zipPath)
    }
    Assert-JourneyZip $zipPath
    $jobs += $name
}
$applied = @()
try {
    foreach ($rel in $jobs) {
        $file = Join-Path $destination $rel
        $temp = Join-Path $staged $rel
        $old = Join-Path $archive $rel
        if ([IO.File]::Exists($file)) {
            if ((Get-Item -LiteralPath $file).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Refusing redirected file: $file"
            }
            [IO.File]::Replace($temp,$file,$old)
        } else {
            [IO.File]::Move($temp,$file)
        }
        $applied = @($rel) + $applied
    }
    Assert-LocalBuilds
} catch {
    foreach ($rel in $applied) {
        $file = Join-Path $destination $rel
        $temp = Join-Path $staged $rel
        $old = Join-Path $archive $rel
        if ([IO.File]::Exists($old)) {
            [IO.File]::Replace($old,$file,$temp)
        } else {
            [IO.File]::Move($file,$temp)
        }
    }
    throw
}
Write-Output "Previous build files preserved in $archive"
