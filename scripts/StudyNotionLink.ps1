# Only local binding. Never authenticates, discovers pages or sends a request.
[CmdletBinding()]
param(
    [ValidateSet('Status','Reserve','Confirm')][string]$Action='Status',
    [string]$ArchiveId, [string]$DataSourceId, [string]$PageId, [string]$VerifiedProjectId
)
$ErrorActionPreference='Stop'
. "$PSScriptRoot/StudyLog.Common.ps1"
$root=Get-StudyPath (Split-Path -Parent $PSScriptRoot)
$info=Get-StudyInstallation $root
if (!$info) { throw 'This helper requires an installed independent project.' }
$path=Join-Path $root 'study/NOTION.local.json'
function Get-NotionKey([string]$Value) {
    if ($Value -notmatch '^(?:[a-f0-9]{32}|[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12})$') { throw 'Expected a Notion ID, not a URL.' }
    $Value.Replace('-','').ToLowerInvariant()
}
$mutex=[Threading.Mutex]::new($false,"Local\AiStudy-$($info.rootHash)")
$locked=$false
try {
    try { $locked=$mutex.WaitOne(10000) } catch [Threading.AbandonedMutexException] { $locked=$true }
    if (!$locked) { throw 'Project busy.' }
    Assert-LocalStudyPath $root $path
    $binding=$null
    if ([IO.File]::Exists($path)) {
        if (!(Test-StudyLocalInput $path)) { throw 'Invalid mapping file.' }
        $binding=Read-StudyJson ([IO.File]::ReadAllText($path))
        if ($binding.projectId -ne $info.projectId -or $binding.state -notin @('pending','linked')) { throw 'Mapping does not belong to this project.' }
        foreach ($field in @('archiveId','dataSourceId')) { $null=Get-NotionKey $binding[$field] }
        if ($binding.state -eq 'linked') { $null=Get-NotionKey $binding.pageId }
    }
    if ($Action -eq 'Status') {
        if ($binding) { [pscustomobject]$binding } else { [pscustomobject]@{projectId=$info.projectId; state='unlinked'} }
        return
    }
    $archive=Get-NotionKey $ArchiveId
    $data=Get-NotionKey $DataSourceId
    if ($archive -eq $data) { throw 'Archive and data source must be distinct.' }
    if ($Action -eq 'Reserve') {
        if ($binding) { throw 'Already reserved or linked. Reconcile the existing row first.' }
        $binding=@{projectId=$info.projectId;state='pending';archiveId=$archive;dataSourceId=$data}
    } else {
        $page=Get-NotionKey $PageId
        if (!$binding -or $binding.archiveId -ne $archive -or $binding.dataSourceId -ne $data -or
            $VerifiedProjectId -ne $info.projectId -or $page -in @($data,$archive)) { throw 'Verify the remote parent and project marker first.' }
        if ($binding.state -eq 'linked') {
            if ($binding.pageId -ne $page) { throw 'Refusing page reassignment.' }
            return
        }
        $binding.state='linked'
        $binding.pageId=$page
    }
    $tmp=Join-Path $root ('study/link-'+[guid]::NewGuid().ToString('N')+'.tmp')
    $stream=[IO.File]::Open($tmp,'CreateNew','Write','None')
    try {
        try {
            $bytes=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json $binding))
            $stream.Write($bytes,0,$bytes.Length)
        } finally { $stream.Dispose() }
        Assert-LocalStudyPath $root $path
        if ($Action -eq 'Reserve') { [IO.File]::Move($tmp,$path) }
        else { [IO.File]::Replace($tmp,$path,[NullString]::Value) }
    } finally {
        Assert-LocalStudyPath $root $tmp
        if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) }
    }
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
