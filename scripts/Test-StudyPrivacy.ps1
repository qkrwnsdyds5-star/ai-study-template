[CmdletBinding()]
param([switch]$IncludeShare)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/StudyLog.Common.ps1"
$root = Get-StudyPath (Split-Path -Parent $PSScriptRoot)
$study = Join-Path $root 'study'
Assert-LocalStudyPath $root $study
$maskPath = Join-Path $study 'MASK.local.txt'
Assert-LocalStudyPath $root $maskPath
$script:literalMasks = @()
if ([IO.File]::Exists($maskPath)) {
    $script:literalMasks = @([IO.File]::ReadAllLines($maskPath) | Where-Object { $_.Length -ge 2 } | Sort-Object Length -Descending)
}

function Get-UnmaskedTextCount($value) {
    if ($value -is [string]) {
        return [int]((Protect-StudyText $value) -cne $value)
    }
    $count = 0
    if ($value -is [Collections.IDictionary]) {
        foreach ($key in $value.Keys) {
            $count += Get-UnmaskedTextCount $value[$key]
        }
    } elseif ($value -is [array]) {
        foreach ($element in $value) { $count += Get-UnmaskedTextCount $element }
    }
    return $count
}

$files = @('WORK_LOG.md','PROMPTS.md','MODELS.md','FAILURES.md','COSTS.md','REPORT.md','NOTES.md','PRESENTATION.local.md','CASES.local.md','state.local.json')
$paths = foreach ($file in $files) { @{ file=$file; path=(Join-Path $study $file) } }
if ($IncludeShare) {
    foreach ($folder in @('study/share','docs/study')) {
        $directory = Join-Path $root $folder
        Assert-LocalStudyPath $root $directory
        if (-not [IO.Directory]::Exists($directory)) { continue }
        foreach ($entry in Get-ChildItem -LiteralPath $directory -File -Force) {
            $paths += @{ file="$folder/$($entry.Name)"; path=$entry.FullName }
        }
    }
}
foreach ($entry in $paths) {
    $file = $entry.file
    $path = $entry.path
    Assert-LocalStudyPath $root $path
    if (-not [IO.File]::Exists($path)) { continue }
    if ($file.Contains('/') -and $path -notmatch '(?i)\.md$') {
        [pscustomobject]@{ File = $file; CandidateFields = 1; Status = '공유 검토 폴더에 Markdown 이외의 파일 발견' }
        continue
    }
    $body = [IO.File]::ReadAllText($path)
    if ($file -eq 'state.local.json') {
        try { $body = Read-StudyJson $body } catch {
            [pscustomobject]@{ File = $file; CandidateFields = $null; Status = '구조 검사 불가' }
            continue
        }
    }
    $candidates = Get-UnmaskedTextCount $body
    [pscustomobject]@{
        File = $file
        CandidateFields = $candidates
        Status = if ($candidates) { '마스킹 후보 발견' } else { '이 규칙으로 탐지한 후보 없음' }
    }
}
