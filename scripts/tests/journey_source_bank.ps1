# Both export and local installation attest the complete set of game inputs.
function Get-JourneySourceBank([string]$ProjectRoot) {
    $bank=[ordered]@{}
    foreach($dir in @('scripts','scenes','assets','themes')) {
        foreach($file in Get-ChildItem -LiteralPath (Join-Path $ProjectRoot $dir) -Recurse -File | Sort-Object FullName) {
            $relative=[IO.Path]::GetRelativePath($ProjectRoot,$file.FullName).Replace('\','/')
            $bank[$relative]=(Get-FileHash -LiteralPath $file.FullName).Hash.ToLowerInvariant()
        }
    }
    foreach($relative in @('project.godot','export_presets.cfg','build/.gdignore','tmp/.gdignore')) { $bank[$relative]=(Get-FileHash -LiteralPath (Join-Path $ProjectRoot $relative)).Hash.ToLowerInvariant() }
    return $bank
}
