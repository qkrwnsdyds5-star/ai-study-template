[CmdletBinding()]
param(
    [ValidateSet('Status','Install','Update')][string]$Action='Status',
    [switch]$Apply,
    [string]$ExpectedRoot
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/Paths.ps1"

function Read-TargetBytes([string]$Name) {
    $path=[IO.Path]::Combine($target,$Name)
    Assert-SetupPath $path
    if ([IO.File]::Exists($path)) { return ,([IO.File]::ReadAllBytes($path)) }
}

function Add-Plan([string]$Name, $Before, [byte[]]$After) {
    $hash=Get-SetupHash $After
    $oldHash=if ($null -ne $Before) { Get-SetupHash $Before }
    if ($hash -eq $oldHash) { return }
    $changes.Add([pscustomobject]@{Name=$Name; Before=$Before; After=$After; OldHash=$oldHash; Hash=$hash})
}

function Merge-SetupBlock([string]$Name) {
    $before=Read-TargetBytes $Name
    $text=if ($null -ne $before) { $StudyUtf8.GetString($before) } else { '' }
    if ($text.Contains([char]0)) { throw "Expected UTF-8: $Name" }
    $lf=if ($text.Contains("$([char]13)$([char]10)")) { [Environment]::NewLine } else { [string][char]10 }
    $begin='# >>> ai-study managed >>>'
    $end='# <<< ai-study managed <<<'
    if ($Name -eq 'AGENTS.md') { $begin="<!-- $begin -->"; $end="<!-- $end -->" }
    $body=$StudyUtf8.GetString($release.Contents[$StudyBlocks[$Name]]).Trim().Replace([Environment]::NewLine,"$([char]10)")
    $block=$begin+$lf+$body.Replace("$([char]10)",$lf)+$lf+$end
    $start=$text.IndexOf($begin,[StringComparison]::Ordinal)
    $last=$text.IndexOf($end,[StringComparison]::Ordinal)
    if ($installed) {
        if ($start -lt 0 -or $last -le $start -or $text.LastIndexOf($begin) -ne $start -or $text.LastIndexOf($end) -ne $last) {
            throw "Missing or duplicate managed section: $Name"
        }
        $length=$last+$end.Length-$start
        $oldBlock=$text.Substring($start,$length)
        if ((Get-SetupHash $StudyUtf8.GetBytes($oldBlock)) -ne $installed.hashes.$Name) { throw "Edited managed section: $Name" }
        if (($start -gt 0 -and $text[$start-1] -ne [char]10) -or $text.Substring($start+$length) -notmatch '^(?:\r?\n|$)') { throw "Changed marker boundary: $Name" }
        $text=$text.Remove($start,$length).Insert($start,$block)
    } else {
        if ($start -ge 0 -or $last -ge 0 -or $text -match '(?i)ai-study managed') { throw "Unowned managed section: $Name" }
        if ($text.Length -gt 0 -and !$text.EndsWith($lf)) { $text+=$lf }
        $text+=$block+$lf
    }
    $hashes[$Name]=Get-SetupHash $StudyUtf8.GetBytes($block)
    $bytes=$StudyUtf8.GetBytes($text)
    if ($Name -eq 'AGENTS.md' -and $bytes.Length -gt 32768) { throw 'Combined AGENTS.md exceeds 32 KiB. Review before merging.' }
    Add-Plan $Name $before $bytes
}

function Write-SetupChange($Change, [switch]$Undo) {
    $path=[IO.Path]::GetFullPath([IO.Path]::Combine($target,$Change.Name))
    $data=if ($Undo) { ,$Change.Before } else { ,$Change.After }
    $expected=if ($Undo) { $Change.Hash } else { $Change.OldHash }
    $dir=[IO.Path]::GetDirectoryName($path)
    if (!$Undo) {
        $cursor=$target
        foreach ($part in $Change.Name.Split('/')) {
            $cursor=[IO.Path]::Combine($cursor,$part)
            if ($cursor -eq $path) { break }
            Assert-SetupPath $cursor -Directory
            if (![IO.Directory]::Exists($cursor)) {
                [void][IO.Directory]::CreateDirectory($cursor)
                $created.Add($cursor)
            }
        }
    }
    $tmp=[IO.Path]::Combine($dir,('.study-'+[guid]::NewGuid().ToString('N')+'.tmp'))
    $owned=$false
    try {
        Assert-SetupPath $path
        if ($null -ne $data) {
            $stream=[IO.File]::Open($tmp,'CreateNew','Write','None')
            $owned=$true
            try { $stream.Write($data,0,$data.Length); $stream.Flush($true) } finally { $stream.Dispose() }
        }
        $current=Read-TargetBytes $Change.Name
        $actual=if ($null -ne $current) { Get-SetupHash $current }
        if ($actual -ne $expected) { throw "Concurrent change: $($Change.Name)" }
        if ($null -eq $data) { [IO.File]::Delete($path) }
        elseif ($null -eq $current) { [IO.File]::Move($tmp,$path) }
        else { [IO.File]::Replace($tmp,$path,[NullString]::Value) }
        $owned=$false
    } finally {
        if ($owned) { Assert-SetupPath $tmp; [IO.File]::Delete($tmp) }
    }
}

if ($Apply -and $Action -eq 'Status') { throw 'Status is read-only.' }
$target=(Get-Location).ProviderPath
Assert-SetupPath $target -Directory -MustExist
if ($Apply -and (!$ExpectedRoot -or $ExpectedRoot -ne $target)) { throw 'ExpectedRoot must exactly match the current project directory.' }
$config=Join-Path $PSScriptRoot 'source.local.json'
Assert-SetupPath $config -MustExist
$source=(ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($config,$StudyUtf8))).source
if (!$source) { throw 'Source unavailable. Ask the user for the original project path.' }
Assert-SetupPath $source -Directory -MustExist
$source=[IO.Path]::GetFullPath($source).TrimEnd('\')
if ($target -eq $HOME -or $target -eq $source -or
    $target.StartsWith($source+'\',[StringComparison]::OrdinalIgnoreCase) -or
    $source.StartsWith($target+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Choose an independent target outside the source.' }

$release=Read-Release $source
$stamp='study/INSTALL.local.json'
$binding=Get-SetupHash $StudyUtf8.GetBytes($target.ToLowerInvariant())
$mutex=[Threading.Mutex]::new($false,"Local\AiStudy-$binding")
$locked=$false
try {
    try { $locked=$mutex.WaitOne(10000) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked) { throw 'Another installation or report is running.' }
    $raw=Read-TargetBytes $stamp
    $installed=if ($null -ne $raw) { ConvertFrom-Json -InputObject ($StudyUtf8.GetString($raw)) }
    $version=if ($installed) { $installed.version } else { 'none' }
    Write-Output "Target: $target"
    Write-Output "Source: $source"
    Write-Output "Installed: $version / Available: $($release.Version)"
    if ($installed) {
        if ($installed.schema -ne 1 -or $installed.rootHash -ne $binding -or $installed.projectId -notmatch '^[0-9a-f]{32}$' -or
            $version -notmatch '^\d+\.\d+\.\d+$') { throw 'Invalid installation record or project moved. No adoption.' }
        if ([version]$version -gt [version]$release.Version) { throw 'Downgrade blocked.' }
    } elseif ($null -ne $raw -or ([IO.Directory]::Exists("$target\study") -and [IO.Directory]::GetFileSystemEntries("$target\study").Length)) {
        throw 'Unmanaged study directory or invalid installation record. Review existing data.'
    }
    foreach ($folder in @('results','results/portfolio-assets','results/presentations')) {
        Assert-SetupPath ([IO.Path]::Combine($target,$folder)) -Directory
    }
    if ((Read-TargetBytes 'AGENTS.override.md').Length) { throw 'AGENTS.override.md takes precedence. Resolve the instruction conflict first.' }
    if (Test-Path -LiteralPath "$target\.git") {
        if ((Get-Item -LiteralPath "$target\.git" -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Linked .git blocked.' }
        $tracked=@(git --no-optional-locks -c core.fsmonitor=false -C $target ls-files -- study/ results/portfolio-assets/ results/presentations/)
        if ($LASTEXITCODE -ne 0 -or $tracked.Count) { throw 'Cannot verify private paths or files already tracked.' }
    }
    $changes=[Collections.Generic.List[object]]::new()
    $hashes=[ordered]@{}
    foreach ($name in $StudyBlocks.Keys) { Merge-SetupBlock $name }
    foreach ($name in $StudyPayload) {
        $bytes=$release.Contents[$name]
        $hashes[$name]=Get-SetupHash $bytes
        $before=Read-TargetBytes $name
        if ($installed) {
            if ($null -eq $before -or (Get-SetupHash $before) -ne $installed.hashes.$name) { throw "Managed file modified or missing: $name" }
        } elseif ($null -ne $before) { throw "Existing file is not managed: $name" }
        Add-Plan $name $before $bytes
    }
    if (!$installed -or $version -ne $release.Version -or $changes.Count) {
        $id=if ($installed) { $installed.projectId } else { [guid]::NewGuid().ToString('N') }
        $record=[ordered]@{schema=1;version=$release.Version;rootHash=$binding;projectId=$id;hashes=$hashes}
        Add-Plan $stamp $raw $StudyUtf8.GetBytes((ConvertTo-Json -InputObject $record -Depth 4))
    }
    foreach ($change in $changes) {
        $kind=if ($null -eq $change.Before) { 'CREATE' } else { 'UPDATE' }
        Write-Output "$kind $($change.Name)"
    }
    if (!$changes.Count) { Write-Output 'Up to date. No writes.'; return }
    if (!$Apply) { Write-Output 'Read-only preview. No writes.'; return }
    if ($Action -eq 'Install' -and $installed) { throw 'Already installed. Explicit Update required.' }
    if ($Action -eq 'Update' -and !$installed) { throw 'Not installed. Explicit Install required.' }
    $created=[Collections.Generic.List[string]]::new()
    $done=[Collections.Generic.Stack[object]]::new()
    try {
        foreach ($change in $changes) {
            Write-SetupChange $change
            $done.Push($change)
            if ((Get-SetupHash (Read-TargetBytes $change.Name)) -ne $change.Hash) { throw 'Post-write integrity check failed.' }
        }
        if (Test-Path -LiteralPath "$target\.git") {
            foreach ($probe in @($stamp,'study/REPORT.md','results/portfolio-assets/check/x.png','results/presentations/check/index.html')) {
                git --no-optional-locks -c core.fsmonitor=false -C $target check-ignore -q -- $probe
                if ($LASTEXITCODE -ne 0) { throw "Git ignore conflict: $probe" }
            }
        }
        Write-Output "Applied $($changes.Count) changes. Version $($release.Version)."
    } catch {
        $reason=$_.Exception.Message
        $failed=@()
        while ($done.Count) {
            $change=$done.Pop()
            try { Write-SetupChange $change -Undo } catch { $failed+=$change.Name }
        }
        $created.Reverse()
        foreach ($folder in $created) {
            try { Assert-SetupPath $folder -Directory; [IO.Directory]::Delete($folder,$false) } catch { $failed+=[IO.Path]::GetFileName($folder) }
        }
        if ($failed.Count) { throw "Rollback incomplete, review: $($failed -join ', '). Cause: $reason" }
        throw "Rolled back. $reason"
    }
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
