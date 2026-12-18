[CmdletBinding()]
param(
    [string[]]$SessionsPath,
    [switch]$Preview,
    [switch]$RenderOnly,
    [switch]$TaskSummaryOnly
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/StudyLog.Common.ps1"
. "$PSScriptRoot/StudyLog.Report.ps1"

$root = Get-StudyPath (Split-Path -Parent $PSScriptRoot)
$study = Join-Path $root 'study'
Assert-LocalStudyPath $root $study
$statePath = Join-Path $study 'state.local.json'
$maskPath = Join-Path $study 'MASK.local.txt'
$notesPath = Join-Path $study 'NOTES.md'
$presentationPath = Join-Path $study 'PRESENTATION.local.md'
$casesPath = Join-Path $study 'CASES.local.md'
foreach ($path in @($statePath, $maskPath, $notesPath, $presentationPath, $casesPath)) { Assert-LocalStudyPath $root $path }
if ($TaskSummaryOnly) {
    if ($RenderOnly -or $Preview -or $SessionsPath) { throw 'Use -TaskSummaryOnly alone.' }
    $RenderOnly = $true
}
if ($RenderOnly -and ($Preview -or $SessionsPath)) { throw '-RenderOnly는 저장된 상태만 사용합니다.' }
if ($RenderOnly -and -not [IO.File]::Exists($statePath)) { throw '먼저 로그를 수집하세요.' }

# Serialize archival and report writes across concurrent report requests.
$mutex = [Threading.Mutex]::new($false, ('Local\AiStudy-' + (Get-StudyKey $root.ToLowerInvariant())))
$locked = $false
try {
    try { $locked = $mutex.WaitOne(15000) }
    catch [Threading.AbandonedMutexException] { $locked = $true }
    if (-not $locked) { throw '다른 기록 작업이 진행 중입니다. 잠시 후 다시 수집해 주세요.' }

    $script:literalMasks = @()
    if ([IO.File]::Exists($maskPath)) {
        $script:literalMasks = @([IO.File]::ReadAllLines($maskPath) | Where-Object { $_.Length -ge 2 } | Sort-Object Length -Descending)
    }
    $installation = Get-StudyInstallation $root
    $archive = @{ version = 1; sessions = @{} }
    if ($installation) { $archive.projectId = $installation.projectId }
    if ([IO.File]::Exists($statePath)) {
        $archive = Read-StudyJson ([IO.File]::ReadAllText($statePath))
        if ($archive.projectId -ne $installation.projectId) {
            throw 'Project identity mismatch. Existing archive was not imported.'
        }
        if ($archive.version -ne 1 -or $archive.sessions -isnot [Collections.IDictionary]) {
            throw '보관 파일 형식을 읽을 수 없습니다. 기존 파일을 보존했습니다.'
        }
        # Apply newly configured masks to previously collected text as well.
        foreach ($old in $archive.sessions.Values) {
            foreach ($record in $old.records.Values) {
                if ($record.text) { $record.text = Protect-StudyText $record.text }
                if ($record.path) { $record.path = Protect-StudyText $record.path }
            }
        }
    }

    if ($RenderOnly) {
        $files = @()
    } elseif ($SessionsPath) {
        # Alternate inputs are for local fixtures, never arbitrary external directories.
        $SessionsPath = @(foreach ($source in $SessionsPath) {
            $normalized = Get-StudyPath $source
            if (-not $normalized.StartsWith($root + '\', [StringComparison]::OrdinalIgnoreCase) -or
                -not (Test-StudyLocalInput $normalized -Directory)) {
                throw '대체 입력 폴더는 프로젝트 안의 로컬 일반 디렉터리여야 합니다.'
            }
            $normalized
        })
    } else {
        # Fixed local source for the installed Windows desktop client.
        $codexDir = Join-Path $env:USERPROFILE '.codex'
        $SessionsPath = @((Join-Path $codexDir 'sessions'), (Join-Path $codexDir 'archived_sessions'))
    }
    if (-not $RenderOnly) { $files = @(foreach ($source in $SessionsPath) { Get-StudyTranscriptFiles $source }) }

    $cutoff = [DateTimeOffset]::UtcNow
    $matched = 0
    $skipped = 0
    $incomplete = 0
    foreach ($file in ($files | Sort-Object -Unique)) {
        try { $parsed = Read-StudySession $file $root $cutoff }
        catch [IO.IOException] { $incomplete++; continue }
        if ($null -eq $parsed) { $skipped++; continue }
        if ($parsed.incomplete) { $incomplete++ }
        $matched++
        $entry = $archive.sessions[$parsed.id]
        if (-not $entry) {
            $entry = @{ start = $parsed.start; records = @{} }
            $archive.sessions[$parsed.id] = $entry
        }
        foreach ($key in $parsed.records.Keys) {
            $entry.records[$key] = $parsed.records[$key]
        }
    }

    $records = @(Get-StudyRecords $archive)
    $summary = Get-StudyUsage $archive
    $snapshot = if ($RenderOnly) { $archive.snapshot } else {
        @{ cutoff = $cutoff.ToString('o'); matched = $matched; skipped = $skipped; incomplete = $incomplete; fixture = $PSBoundParameters.ContainsKey('SessionsPath') }
    }
    if ($TaskSummaryOnly) {
        return (Get-StudyTasks $summary (Get-StudyPresentation $presentationPath) $records $snapshot).summary
    }
    $counts = [ordered]@{
        Cutoff = $snapshot.cutoff
        MatchedLogs = $snapshot.matched
        SkippedLogs = $snapshot.skipped
        IncompleteReads = $snapshot.incomplete
        ArchivedSessions = $archive.sessions.Count
        Prompts = @($records | Where-Object kind -eq 'prompt').Count
        Tools = @($records | Where-Object kind -eq 'tool').Count
        InnerTools = @($records | Where-Object kind -eq 'inner_tool').Count
        Models = @($records | Where-Object kind -eq 'model' | Select-Object -ExpandProperty model -Unique).Count
        ConfirmedErrors = @($records | Where-Object kind -eq 'error').Count
        FeedbackCandidates = @($records | Where-Object kind -eq 'feedback').Count
        TotalTokens = $summary.values.total_tokens
        CountedResponses = $summary.responses
        LegacySessions = $summary.legacy
        UnreconciledSessions = $summary.unreconciled
    }
    if (-not $Preview) {
        [void][IO.Directory]::CreateDirectory($study)
        if (-not $archive.changes) { $archive.changes = @{} }
        $currentChanges = @(Get-StudyChanges $root)
        if (-not $RenderOnly) {
            foreach ($change in $currentChanges) {
                $key = Get-StudyKey "$($change.status)|$($change.path)"
                if (-not $archive.changes.ContainsKey($key)) {
                    $archive.changes[$key] = @{ status = $change.status; path = $change.path; when = $cutoff.ToString('o') }
                }
            }
            foreach ($change in $archive.changes.Values) { $change.path = Protect-StudyText $change.path }
            $archive.snapshot = $snapshot
            Write-StudyFile $root $statePath (ConvertTo-Json -InputObject $archive -Depth 20 -Compress)
        }
        Write-StudyReports $root $study $records $summary $counts $notesPath $currentChanges @($archive.changes.Values) $presentationPath $casesPath $snapshot
    }
    [pscustomobject]$counts
} finally {
    if ($locked) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
