# Windows PowerShell 5.1. File names are fixed in the installed helper, never read from a project.
$StudyPayload = @(
    '.agents/skills/ai-study-report/SKILL.md',
    '.agents/skills/ai-study-notion/SKILL.md',
    '.agents/skills/ai-study-presentation/SKILL.md',
    '.agents/skills/ai-study-presentation/DESIGN.md',
    '.agents/skills/ai-study-presentation/agents/openai.yaml',
    'scripts/StudyLog.Common.ps1', 'scripts/StudyLog.Report.ps1',
    'scripts/Update-StudyLog.ps1', 'scripts/Test-StudyLog.ps1', 'scripts/Test-StudyPrivacy.ps1',
    'scripts/Build-StudyPresentation.ps1', 'scripts/presentation/template.html',
    'scripts/StudyNotionLink.ps1', 'docs/study/README.md', 'docs/study/PORTFOLIO.template.md'
)
$StudyBlocks = [ordered]@{'AGENTS.md'='setup/AGENTS.block.md'; '.gitignore'='setup/gitignore.block'}
$StudyUtf8 = [Text.UTF8Encoding]::new($false,$true)

function Get-SetupHash([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash($Bytes)).Replace('-','').ToLowerInvariant() }
    finally { $sha.Dispose() }
}

function Assert-SetupPath([string]$Path, [switch]$Directory, [switch]$MustExist) {
    if ($Path -notmatch '^[a-z]:[\\/][^:]+$' -or $Path -match '(?:^|[\\/])(?:\.{1,2}|\.git)(?:[\\/]|$)|[ .](?:[\\/]|$)') {
        throw 'Use an absolute, local path without traversal or Git internals.'
    }
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\')
    $drive = [IO.Path]::GetPathRoot($full)
    if ($full.Length -le 3 -or [IO.DriveInfo]::new($drive).DriveType -ne 'Fixed') { throw 'Expected a local fixed drive.' }
    $cursor = $drive
    foreach ($part in $full.Substring(3).Split('\')) {
        $cursor = [IO.Path]::Combine($cursor,$part)
        try { $attrs = [IO.File]::GetAttributes($cursor) }
        catch [IO.FileNotFoundException] { if ($MustExist) { throw 'Required file or directory is missing.' }; break }
        catch [IO.DirectoryNotFoundException] { if ($MustExist) { throw 'Required directory is missing.' }; break }
        if ($attrs -band [IO.FileAttributes]::ReparsePoint) { throw 'Blocked symlink, junction or other reparse point.' }
        if ([bool]($attrs -band [IO.FileAttributes]::Directory) -ne ($cursor -ne $full -or $Directory.IsPresent)) {
            throw 'File and directory conflict.'
        }
    }
}

function Read-Release([string]$Source) {
    Assert-SetupPath $Source -Directory -MustExist
    $manifest = [IO.Path]::Combine($Source,'setup\release.json')
    Assert-SetupPath $manifest -MustExist
    $release = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($manifest,$StudyUtf8))
    if ($release.version -notmatch '^\d+\.\d+\.\d+$') { throw 'Invalid release version.' }
    $expected = @($StudyPayload) + @($StudyBlocks.Values)
    if (@($release.files.PSObject.Properties).Count -ne $expected.Count) { throw 'Unexpected release entries.' }
    $contents = @{}
    foreach ($name in $expected) {
        $path = [IO.Path]::Combine($Source,$name)
        Assert-SetupPath $path -MustExist
        $data = [IO.File]::ReadAllBytes($path)
        # Compare UTF-8 release text with LF endings even on a CRLF checkout.
        $normalized = $StudyUtf8.GetString($data).Replace([Environment]::NewLine,"$([char]10)")
        if ((Get-SetupHash $StudyUtf8.GetBytes($normalized)) -ne $release.files.$name) {
            throw "Unreleased or modified source: $name"
        }
        $contents[$name] = $data
    }
    [pscustomobject]@{Version=$release.version; Contents=$contents}
}
