# Windows PowerShell 5.1 / PowerShell 7. Read only, including Git refs.
param(
    [string]$ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path,
    [switch]$PassThru
)
$ErrorActionPreference = 'Stop'
$baseCommit = 'ed402676eca73b25ea506297d3baf83a20540bdc'
$integration = 'codex/b1-journey'
$projectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
function Read-JourneyFile([string]$Relative) {
    $path = Join-Path $projectRoot $Relative
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Incorrect game baseline. Missing $Relative. Start from origin/$integration."
    }
    return [IO.File]::ReadAllText($path)
}
foreach ($marker in @('tmp/.gdignore','build/.gdignore')) {
    [void](Read-JourneyFile $marker)
}
if ((Read-JourneyFile 'export_presets.cfg') -notmatch '(?m)^exclude_filter="[^"]*\btmp/\*[,"]') {
    throw 'Exclude temporary reference art from the playable package.'
}
$config = Read-JourneyFile 'project.godot'
if ($config -cnotmatch '(?m)^config/version="(B1-Journey\.(\d+))"\r?$' -or [int]$Matches[2] -lt 2) {
    throw 'Expected B1-Journey.2 or newer in project.godot. Check the worktree before editing or exporting.'
}
$version = $Matches[1]
if ($config -cnotmatch '(?m)^run/main_scene="res://scenes/Main.tscn"\r?$' -or
    -not (Read-JourneyFile 'scenes/Main.tscn').Contains('res://scripts/Main.gd') -or
    -not (Read-JourneyFile 'scripts/Main.gd').Contains('res://scripts/campaign/ChapterSceneRegistry.gd') -or
    (Read-JourneyFile 'scripts/campaign/ChapterSceneRegistry.gd') -notmatch 'READY_CHAPTERS[^\r\n]+\[1,\s*2,\s*3,\s*4,\s*5,\s*6\]') {
    throw 'The active scene must enter the six-chapter journey.'
}
$coordinator = Read-JourneyFile 'scripts/campaign/ChapterRun.gd'
if (-not $coordinator.Contains('res://scripts/systems/JourneyOverdrive.gd') -or
    -not $coordinator.Contains('damage_resolved.connect(_on_damage_charge') -or
    -not $coordinator.Contains('Charge.from_kill(')) {
    throw 'The playable ChapterRun is missing role and Boss damage charging. A legacy Main fixture is insufficient.'
}
foreach ($path in @('scripts/systems/JourneyOverdrive.gd','scripts/ui/JourneyRouteMap.gd','scripts/ui/JourneyBuildTree.gd',
                     'scripts/effects/B1BossCrests.gd','scripts/world/B1FloorMaterials.gd','scripts/ui/B1ShopIcons.gd')) {
    if (-not (Read-JourneyFile $path).Length) { throw "Empty production file $path" }
}
$runner = Read-JourneyFile 'scripts/tests/run_tests.ps1'
$exporter = Read-JourneyFile 'scripts/tests/verify_endless_package.ps1'
foreach ($fixture in @('JourneyOverdriveTest','ChapterRewardRetryTest','JourneyBossTacticsTest','B1BossPresentationTest',
                        'B1WorldArtTest','B1ShopPresentationTest','CampaignFieldGuideTest')) {
    if (-not $runner.Contains('"' + $fixture + '"') -or -not $exporter.Contains("'" + $fixture + "'")) {
        throw "Required source or PCK regression missing: $fixture"
    }
}
$branch = 'source-archive'
$head = ''
if (Test-Path -LiteralPath (Join-Path $projectRoot '.git')) {
    $head = git -C $projectRoot rev-parse --verify HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Cannot determine project HEAD' }
    $branch = git -C $projectRoot branch --show-current
    if (-not $branch) { $branch = 'detached' }
    $ref = "refs/remotes/origin/$integration"
    git -C $projectRoot show-ref --verify --quiet $ref
    $hasRef = $LASTEXITCODE -eq 0
    $shallow = (git -C $projectRoot rev-parse --is-shallow-repository) -eq 'true'
    $anchors = @()
    if (-not $shallow) { $anchors += $baseCommit }
    if ($hasRef) { $anchors += $ref }
    if (-not $anchors.Count) { Write-Warning 'Shallow checkout without the integration ref. History unavailable, checking sources only.' }
    foreach ($anchor in $anchors) {
        git -C $projectRoot merge-base --is-ancestor $anchor HEAD
        if ($LASTEXITCODE -ne 0) { throw "Branch $branch at $head does not contain $anchor. Check worktrees and integrate the journey first." }
    }
} else {
    Write-Warning 'No Git metadata. Checking game entry and contracts only.'
}
Write-Host "JOURNEY BASELINE PASS: $version | $branch | $head | $projectRoot"
if ($PassThru) {
    [pscustomobject]@{version=$version; branch=$branch; source_parent=$head}
}
