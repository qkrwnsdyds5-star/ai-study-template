[CmdletBinding()]
param([switch]$Apply)
$ErrorActionPreference='Stop'
$source=[IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))
$package=Join-Path $source 'setup/ai-study-setup'
. "$package/Paths.ps1"
$release=Read-Release $source
$dest=[IO.Path]::Combine($HOME,'.agents','skills','ai-study-setup')
Assert-SetupPath $dest -Directory
$files=[ordered]@{}
foreach ($file in @('SKILL.md','Paths.ps1','Invoke-StudySetup.ps1')) {
    $from=Join-Path $package $file
    Assert-SetupPath $from -MustExist
    $files[$file]=[IO.File]::ReadAllBytes($from)
}
$files['source.local.json']=$StudyUtf8.GetBytes((ConvertTo-Json -InputObject @{source=$source}))
Write-Output "Source: $source / Release: $($release.Version)"
Write-Output "User skill: $dest"
if ([IO.Directory]::Exists($dest)) {
    foreach ($name in $files.Keys) {
        $path=Join-Path $dest $name
        Assert-SetupPath $path -MustExist
        if ((Get-SetupHash ([IO.File]::ReadAllBytes($path))) -ne (Get-SetupHash $files[$name])) {
            throw "Existing user skill differs: $name. Review before replacing."
        }
    }
    Write-Output 'Already registered. No writes.'
    return
}
$files.Keys
if (!$Apply) { return }
$parent=[IO.Path]::GetDirectoryName($dest)
$stage=Join-Path $parent ('.ai-study-'+[guid]::NewGuid().ToString('N'))
Assert-SetupPath $stage -Directory
[void][IO.Directory]::CreateDirectory($stage)
try {
    foreach ($name in $files.Keys) {
        $path=Join-Path $stage $name
        Assert-SetupPath $path
        $stream=[IO.File]::Open($path,'CreateNew','Write','None')
        try { $stream.Write($files[$name],0,$files[$name].Length) } finally { $stream.Dispose() }
    }
    Assert-SetupPath $dest -Directory
    [IO.Directory]::Move($stage,$dest)
} finally {
    if ([IO.Directory]::Exists($stage)) {
        Assert-SetupPath $stage -Directory
        foreach ($name in $files.Keys) {
            $path=Join-Path $stage $name
            Assert-SetupPath $path
            if ([IO.File]::Exists($path) -and (Get-SetupHash ([IO.File]::ReadAllBytes($path))) -eq (Get-SetupHash $files[$name])) { [IO.File]::Delete($path) }
        }
        [IO.Directory]::Delete($stage,$false)
    }
}
