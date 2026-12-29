param(
    [Parameter(Mandatory)][ValidatePattern('^[a-z0-9][a-z0-9_-]{2,80}$')][string]$CandidateId
)
$ErrorActionPreference='Stop'
$taskRoot=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$taskEngine=$env:GODOT_BIN
if([string]::IsNullOrWhiteSpace($taskEngine)) {
    $taskEngine=(Get-ChildItem -LiteralPath (Join-Path $env:LOCALAPPDATA 'Microsoft/WinGet/Packages') -Filter 'Godot_v4.7-stable_win64_console.exe' -File -Recurse | Select-Object -First 1).FullName
}
if(-not $taskEngine -or -not (Test-Path -LiteralPath $taskEngine -PathType Leaf)) { throw 'Set GODOT_BIN to the Godot 4.7 console executable.' }
$taskEngine=(Resolve-Path -LiteralPath $taskEngine).Path
$taskCandidate=Join-Path $taskRoot ('build/playtest/'+$CandidateId)
$taskEvidence=Join-Path $taskRoot ('build/diagnostics/campaign-goal/'+$CandidateId)
$taskViews=Join-Path $taskRoot ('build/diagnostics/campaign-goal/'+$CandidateId+'-views')
$taskJourney=$taskViews+'-journey'
$taskCombat=$taskViews+'-combat'
$taskBurn=$taskViews+'-burn'
foreach($path in @($taskCandidate,$taskEvidence,$taskViews,$taskJourney,$taskCombat,$taskBurn)) { if(Test-Path -LiteralPath $path) { throw ('Refusing existing artifact/evidence: '+$path) } }
$taskForbidden='SCRIPT ERROR|ERROR:|TEST FAIL:|ObjectDB instances were leaked|RID.+leaked|resources still in use'
function PhysicsArgs([int]$rate) { return @('--',('--ticks='+$rate)) }
foreach($rate in @(30,60,120)) {
    $argsCheck=@(PhysicsArgs $rate)
    if($argsCheck.Count -ne 2 -or $argsCheck[1] -cne ('--ticks='+$rate)) { throw 'Physics CLI argument contract failed' }
}
. (Join-Path $PSScriptRoot 'journey_source_bank.ps1')
$taskBaseline = & (Join-Path $PSScriptRoot 'check_journey_baseline.ps1') -ProjectRoot $taskRoot -PassThru
function Confirm-ScreenEvidence($run,[int]$checks) {
    $screenPath=Join-Path $run.views 'report.json'
    $screen=Get-Content -LiteralPath $screenPath -Raw -Encoding utf8 | ConvertFrom-Json
    if($screen.passed -ne $true -or $screen.failures.Count -or $screen.checks -ne $checks -or $screen.pck_hash_checked_in_driver -ne $true -or
       $screen.pck_sha256 -cne $taskPackHash -or $screen.driver_sha256 -cne $taskBank[$run.source] -or -not $screen.adapter -or -not $screen.driver) {
        throw ('GPU evidence does not match the frozen driver and pack: '+$run.name)
    }
    $sizes=@(960,1280,1920)
    if($run.name -eq 'VerifyBurnFlashPixels') {
        $sizes=@(320)
        if($screen.captures.Count -ne 17) { throw 'Incomplete burn flash controls' }
    }
    if($run.name -eq 'VerifyCombatReadability') {
        $sizes=@(960,1280)
        if($screen.group -cne 'all' -or $screen.frames_per_sequence -ne 72 -or $screen.threats.Count -ne 144) { throw 'Incomplete combat sequence' }
    }
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach($entry in $screen.captures) {
        $capture=[IO.Path]::GetFullPath($entry.file)
        $relative=[IO.Path]::GetRelativePath($run.views,$capture)
        if([IO.Path]::IsPathRooted($relative) -or $relative.StartsWith('..') -or -not $seen.Add($capture) -or
           [IO.Path]::GetExtension($capture) -cne '.png' -or (Get-FileHash -LiteralPath $capture).Hash.ToLowerInvariant() -cne $entry.sha256) {
            throw ('Invalid GPU capture: '+$relative)
        }
    }
    foreach($width in $sizes) {
        $frames=@($screen.captures | Where-Object width -EQ $width)
        if(-not $frames.Count) { throw ('GPU evidence missing width '+$width) }
        if($run.name -eq 'VerifyJourneyScreens') {
            $pages=@($frames | ForEach-Object { $_.state })
            foreach($key in @('new-cover','regions','guide-engineering','briefing','route','workshop','calibrated','carry-preview','shop-first')) {
                if($key -cnotin $pages) { throw ('Missing journey view '+$key+' at '+$width) }
            }
        }
        if($run.name -eq 'VerifyCombatReadability') {
            $states=@($frames | ForEach-Object { $_.state })
            foreach($key in @('paused-build','paused-engineering','shop-boss','defeat','boss-direction','collect-1','combo-15')) {
                if($key -cnotin $states) { throw ('Missing combat view '+$key+' at '+$width) }
            }
        }
        if($run.fixed -and @($frames | Where-Object { [IO.Path]::GetFileName($_.file) -cmatch '^threat-[0-9]{3}\.png$' }).Count -ne 72) { throw 'Incomplete GPU captures' }
    }
    return @{screenshots=$seen.Count;adapter=$screen.adapter;driver=$screen.driver;report_sha256=(Get-FileHash -LiteralPath $screenPath).Hash.ToLowerInvariant()}
}
$taskBank=Get-JourneySourceBank $taskRoot
New-Item -ItemType Directory -Path $taskCandidate,$taskEvidence | Out-Null
$taskExe=Join-Path $taskCandidate 'five-minute-overdrive.exe'
$taskPack=Join-Path $taskCandidate 'five-minute-overdrive.pck'
& $taskEngine --headless --audio-driver Dummy --path $taskRoot --export-release 'Windows Desktop' $taskExe *> (Join-Path $taskEvidence 'export.log')
$taskExit=$LASTEXITCODE
$taskText=Get-Content -LiteralPath (Join-Path $taskEvidence 'export.log') -Raw
if($taskExit -ne 0 -or $taskText -match $taskForbidden -or -not (Test-Path -LiteralPath $taskExe) -or -not (Test-Path -LiteralPath $taskPack)) { throw "Export failed exit=$taskExit" }
foreach($path in @('res://scripts/tests/','res://scripts/art/','res://assets/art/source/','res://docs/','res://tmp/','res://build/')) { if($taskText.Contains($path)) { throw ('Author source exported: '+$path) } }
if((Get-Item -LiteralPath $taskPack).Length -le 0 -or (Get-Item -LiteralPath $taskPack).Length -gt 30MB) { throw 'PCK size budget failed' }
$taskPackHash=(Get-FileHash -LiteralPath $taskPack).Hash.ToLowerInvariant()
$taskExeHash=(Get-FileHash -LiteralPath $taskExe).Hash.ToLowerInvariant()
$taskNames=@('AutoAttackTest','JourneyOverdriveTest','B1BossPresentationTest','JourneyBossTacticsTest','B1ShopPresentationTest','B1WorldArtTest','CampaignLoopRulesTest','CampaignLoopIntegrationTest','CampaignLoopCapacityTest','CampaignSixChapterCarryFlowTest','CampaignCarrySettlementUITest','CampaignTerrainDestructionTest','CampaignTerrainProjectileTest','CampaignStepTrapIntegrationTest','CampaignStepTrapPhysicsTest','ProjectileFirstImpactTest','GrenadeTerrainTest','LaserTerrainTest','AoeTerrainTest','MobilityTerrainTest','EnemyTerrainAttackTest','ArchivePageWidthTest')
$taskNames+=@('CampaignFieldGuideTest','CampaignJourneyRecoveryTest','CampaignRecoveryMenuTest','CampaignCloseFailureTest','CampaignBossCloseTest','CampaignOfferSeedTest',
              'CampaignSettlementSlotsTest','CampaignSettlementExhaustionTest','ChapterDecisionTest','ChapterBriefingFlowTest','ChapterRewardRetryTest','ChapterBuildGuideTest',
              'ChapterCombatFeedbackTest','ChapterDamageRecapTest','ChapterBurnFlashTest','NurseryChapterTest','CampaignPendingRewardRecoveryTest',
              'BossEntranceIndicatorTest','NurseryEncounterTest','NurseryReinforcementTest',
              'FoundryChapterTest','SaltChapterTest','ArchiveChapterTest','EchoChapterTest','RiftChapterTest','GameplayDescriptionsTest')
$taskRuns=@()
$taskRuns+=@{name='VerifyEndlessPackedResources';source='scripts/art/VerifyEndlessPackedResources.gd';marker='VerifyEndlessPackedResources';extra=@()}
foreach($name in $taskNames) { $taskRuns+=@{name=$name;source='scripts/tests/'+$name+'.gd';marker=$name;extra=@()} }
foreach($rate in @(30,60,120)) { $taskRuns+=@{name='CampaignFirstBossSeedEmissionRegression_'+$rate;source='scripts/tests/CampaignFirstBossSeedEmissionRegression.gd';marker='CampaignFirstBossSeedEmissionRegression';extra=@(PhysicsArgs $rate)} }
foreach($rate in @(30,60,120)) {
    $taskRuns+=@{name='PlayerCrowdedCornerTest_'+$rate;source='scripts/tests/PlayerCrowdedCornerTest.gd';marker='PlayerCrowdedCornerTest';extra=@('--',('--physics-hz='+$rate));fixed=$rate}
}
$taskRuns+=@{name='ChapterDashReadabilityTest';source='scripts/tests/ChapterDashReadabilityTest.gd';marker='ChapterDashReadabilityTest';extra=@();fixed=60}
$taskRuns+=@{name='VerifyEndlessPackedViews';source='scripts/art/VerifyEndlessPackedViews.gd';marker='VerifyEndlessPackedViews';extra=@('--',$taskViews,$taskPackHash);gpu=$true;views=$taskViews}
$taskRuns+=@{name='VerifyJourneyScreens';source='scripts/art/VerifyJourneyScreens.gd';marker='VerifyJourneyScreens';extra=@('--',$taskJourney,$taskPackHash);gpu=$true;views=$taskJourney}
$taskRuns+=@{name='VerifyCombatReadability';source='scripts/art/VerifyCombatReadability.gd';marker='VerifyCombatReadability';extra=@('--',$taskCombat,$taskPackHash);gpu=$true;views=$taskCombat;fixed=30}
$taskRuns+=@{name='VerifyBurnFlashPixels';source='scripts/art/VerifyBurnFlashPixels.gd';marker='VerifyBurnFlashPixels';extra=@('--',$taskBurn,$taskPackHash);gpu=$true;views=$taskBurn}
Copy-Item -LiteralPath (Join-Path $taskRoot 'scripts/tests/TestSupport.gd') -Destination $taskEvidence
if((Get-FileHash -LiteralPath (Join-Path $taskEvidence 'TestSupport.gd')).Hash.ToLowerInvariant() -ne $taskBank['scripts/tests/TestSupport.gd']) { throw 'External test support differs' }
foreach($run in $taskRuns) {
    $target=Join-Path $taskEvidence ($run.name+'.gd')
    Copy-Item -LiteralPath (Join-Path $taskRoot $run.source) -Destination $target
    if((Get-FileHash -LiteralPath $target).Hash.ToLowerInvariant() -ne $taskBank[$run.source]) { throw ('External fixture differs: '+$run.name) }
}
$taskResults=@()
$priorPack=$env:VERIFY_JOURNEY_PCK
Push-Location $taskCandidate
try {
    $env:VERIFY_JOURNEY_PCK=$taskPack
    foreach($run in $taskRuns) {
        $log=Join-Path $taskEvidence ($run.name+'.log')
        $engineArgs=@('--audio-driver','Dummy','--max-fps','120','--main-pack',$taskPack,'--script',(Join-Path $taskEvidence ($run.name+'.gd')),'--quit-after','18000')
        if(-not $run.gpu) { $engineArgs=@('--headless')+$engineArgs }
        else { $engineArgs+=@('--position','-24000,-24000') }
        if($run.name -eq 'VerifyBurnFlashPixels') { $engineArgs+=@('--resolution','320x320','--rendering-method','forward_plus','--rendering-driver','vulkan') }
        elseif($run.views -and $run.name -ne 'VerifyEndlessPackedViews') { $engineArgs+=@('--resolution','960x540') }
        if($run.fixed) { $engineArgs+=@('--fixed-fps',[string]$run.fixed) }
        $engineArgs+=$run.extra
        & $taskEngine @engineArgs *> $log
        $actualExit=$LASTEXITCODE; $output=Get-Content -LiteralPath $log -Raw
        $passes=[regex]::Matches($output,('(?m)^TEST PASS: '+[regex]::Escape($run.marker)+' ([1-9][0-9]*)\r?$'))
        if($actualExit -ne 0 -or $passes.Count -ne 1 -or $output -match $taskForbidden) { throw ('Actual PCK fixture failed: '+$run.name+' exit='+$actualExit+' log='+$log) }
        $taskResults+=@{name=$run.name;actual_exit=$actualExit;assertions=[int]$passes[0].Groups[1].Value;log_sha256=(Get-FileHash -LiteralPath $log).Hash.ToLowerInvariant();fixture_sha256=$taskBank[$run.source]}
        if($run.views) { $taskResults[-1].gpu=Confirm-ScreenEvidence $run ([int]$passes[0].Groups[1].Value) }
        Write-Output ('ENDLESS PACKAGE SUITE PASS: '+$run.name+' '+$passes[0].Groups[1].Value+' exit='+$actualExit)
    }
    # Release startup is a distinct claim; release templates need not execute external scripts.
    & $taskExe --headless --audio-driver Dummy --quit-after 120 *> (Join-Path $taskEvidence 'exe-startup.log')
    $taskStartupExit=$LASTEXITCODE
    if($taskStartupExit -ne 0 -or (Get-Content -LiteralPath (Join-Path $taskEvidence 'exe-startup.log') -Raw) -match $taskForbidden) { throw ('Release EXE startup failed: '+$taskStartupExit) }
} finally { $env:VERIFY_JOURNEY_PCK=$priorPack; Pop-Location }
if((Get-FileHash -LiteralPath $taskPack).Hash.ToLowerInvariant() -ne $taskPackHash -or (Get-FileHash -LiteralPath $taskExe).Hash.ToLowerInvariant() -ne $taskExeHash) { throw 'Candidate bytes changed during verification' }
$taskAfter=Get-JourneySourceBank $taskRoot
if(($taskBank | ConvertTo-Json -Depth 5 -Compress) -cne ($taskAfter | ConvertTo-Json -Depth 5 -Compress)) { throw 'Source changed during package verification' }
$taskReport=[ordered]@{schema=1;passed=$true;baseline=$taskBaseline;exe=$taskExe;exe_sha256=$taskExeHash;pck=$taskPack;pck_sha256=$taskPackHash;pck_bytes=(Get-Item -LiteralPath $taskPack).Length;source_bank=$taskBank;results=$taskResults;exe_startup_actual_exit=$taskStartupExit;gpu_report=(Join-Path $taskViews 'report.json');scope='Same compiled PCK behavior via editor engine with external byte-exact fixtures; release EXE startup separately. Controlled GPU views require human/agent inspection; not natural victories, OS input or performance acceptance.'}
$taskReport | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $taskEvidence 'package-report.json') -Encoding utf8
Write-Output ('ENDLESS PACKAGE PASS: '+$taskResults.Count+' fixtures, EXE startup exit='+$taskStartupExit+', PCK SHA256='+$taskPackHash)
