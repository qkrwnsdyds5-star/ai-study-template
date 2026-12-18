# Maintainer-only. Inspect payload diffs before publishing a new allowlist digest.
[CmdletBinding()]
param([Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version)
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
. "$root/setup/ai-study-setup/Paths.ps1"
$manifest=Join-Path $root 'setup/release.json'
Assert-SetupPath $manifest
if ([IO.File]::Exists($manifest)) {
    $current=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($manifest))
    if ([version]$current.version -ge [version]$Version) { throw 'Increase the release version.' }
}
$hashes=[ordered]@{}
foreach ($name in @($StudyPayload)+@($StudyBlocks.Values)) {
    $path=Join-Path $root $name
    Assert-SetupPath $path -MustExist
    $data=$StudyUtf8.GetString([IO.File]::ReadAllBytes($path)).Replace([Environment]::NewLine,"$([char]10)")
    $hashes[$name]=Get-SetupHash $StudyUtf8.GetBytes($data)
}
$bytes=$StudyUtf8.GetBytes((ConvertTo-Json -InputObject ([ordered]@{version=$Version;files=$hashes}) -Depth 4))
$tmp=Join-Path $root ('setup/release-'+[guid]::NewGuid().ToString('N')+'.tmp')
$stream=[IO.File]::Open($tmp,'CreateNew','Write','None')
try { $stream.Write($bytes,0,$bytes.Length) } finally { $stream.Dispose() }
if ([IO.File]::Exists($manifest)) { [IO.File]::Replace($tmp,$manifest,[NullString]::Value) }
else { [IO.File]::Move($tmp,$manifest) }
Write-Output "Release $Version / $($hashes.Count) inputs"
