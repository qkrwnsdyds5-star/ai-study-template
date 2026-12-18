[CmdletBinding()]
param([switch]$RealLogs)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/StudyLog.Common.ps1"
$root = Get-StudyPath (Split-Path -Parent $PSScriptRoot)
$sandbox = Join-Path (Join-Path $root 'study') ('selftest-' + [Guid]::NewGuid().ToString('N'))
Assert-LocalStudyPath $root $sandbox
$project = Join-Path $sandbox 'project'
$other = Join-Path $sandbox 'project-other'
$subfolder = Join-Path $project 'subfolder'
$nested = Join-Path $project 'nested-repo'
$sessions = Join-Path $project 'fixture-sessions'
$archived = Join-Path $project 'fixture-archive'
$now = '2026-12-18T03:12:00.000Z'

function Assert-Test([bool]$ok, [string]$name) {
    if (-not $ok) { throw "FAIL $name" }
    Write-Output "PASS $name"
}

function New-FixtureRow([string]$type, [hashtable]$payload) {
    ConvertTo-Json -InputObject @{ timestamp=$now; type=$type; payload=$payload } -Depth 15 -Compress
}

function New-FixtureUsage([long]$count) {
    @{ input_tokens=$count; output_tokens=0; total_tokens=$count; reasoning_output_tokens=0; cached_input_tokens=2; cache_write_input_tokens=0 }
}

$junction = Join-Path $sessions 'linked'
try {
    foreach ($dir in @($project, $other, $subfolder, (Join-Path $nested '.git'), $sessions, $archived, (Join-Path $project 'scripts'))) {
        [void][IO.Directory]::CreateDirectory($dir)
    }
    Copy-Item -LiteralPath "$PSScriptRoot/Update-StudyLog.ps1","$PSScriptRoot/StudyLog.Common.ps1","$PSScriptRoot/StudyLog.Report.ps1","$PSScriptRoot/Test-StudyPrivacy.ps1" -Destination (Join-Path $project 'scripts')
    $collector = Join-Path $project 'scripts/Update-StudyLog.ps1'
    $session1 = Join-Path $sessions 'modern.jsonl'
    $session2 = Join-Path $archived 'legacy.jsonl'
    $feedbackPrompt = "다시 해 주세요. 첫 줄.`n둘째 줄: API_KEY=synthetic-fake-value 이메일 fixture@example.test`n전화: 010-9999-8888`nCookie: session=fixture-cookie-secret`nAuthorization: Bearer synthetic-bearer-fixture"
    $modern = @(
        New-FixtureRow 'session_meta' @{ id='fixture-current'; cwd=$project }
        New-FixtureRow 'event_msg' @{ type='task_started'; turn_id='fixture-turn' }
        New-FixtureRow 'turn_context' @{ cwd=$subfolder; turn_id='fixture-turn'; model='fixture-model'; effort='medium' }
        New-FixtureRow 'response_item' @{ type='message'; role='user'; id='environment'; content=@(@{ type='input_text'; text='<environment_context>private-context-fixture</environment_context>' }) }
        New-FixtureRow 'response_item' @{ type='message'; role='user'; id='original'; content=@(@{ type='input_text'; text=$feedbackPrompt }) }
        New-FixtureRow 'event_msg' @{ type='user_message'; message=$feedbackPrompt }
        New-FixtureRow 'response_item' @{ type='custom_tool_call'; name='functions.exec'; call_id='fixture-tool'; input='text(await tools.exec_command({cmd:"fixture"}));' }
        New-FixtureRow 'event_msg' @{ type='item_completed'; turn_id='fixture-turn'; item=@{type='CommandExecution'; id='fixture-test'; command='npm test'; exit_code=1; status='failed'; aggregated_output='Cannot find module. Fixture-sensitive-output.'} }
        New-FixtureRow 'event_msg' @{ type='item_completed'; turn_id='fixture-turn'; item=@{type='CommandExecution'; id='fixture-test-fixed'; command='npm test'; exit_code=0; status='completed'} }
        New-FixtureRow 'response_item' @{ type='custom_tool_call_output'; call_id='fixture-tool'; output=@(@{type='text';text='{"chunk_id":"fixture-a","wall_time_seconds":1,"exit_code":0,"output":""}'}, @{type='text';text='{"chunk_id":"fixture-a","wall_time_seconds":1,"exit_code":0,"output":""}'}) }
        New-FixtureRow 'response_item' @{ type='custom_tool_call'; name='exec'; call_id='fixture-write'; input='text(await tools.write_stdin({session_id:1}));' }
        New-FixtureRow 'response_item' @{ type='custom_tool_call_output'; call_id='fixture-write'; output='Script running with cell ID fixture:1' }
        New-FixtureRow 'response_item' @{ type='function_call'; name='wait'; call_id='fixture-wait'; arguments='{"cell_id":"fixture:1"}' }
        New-FixtureRow 'response_item' @{ type='function_call_output'; call_id='fixture-wait'; output=@(@{type='text';text='{"chunk_id":"fixture-b","wall_time_seconds":1,"exit_code":0,"output":""}'}) }
        New-FixtureRow 'response_item' @{ type='custom_tool_call'; name='exec'; call_id='fixture-patch'; input='text(await tools.apply_patch("fixture"));' }
        New-FixtureRow 'event_msg' @{ type='item_completed'; item=@{type='FileChange'; id='fixture-file-change'; status='completed'} }
        New-FixtureRow 'response_item' @{ type='custom_tool_call_output'; call_id='fixture-patch'; output=@(@{type='text';text='{}'}) }
        New-FixtureRow 'response_item' @{ type='custom_tool_call'; name='exec'; call_id='fixture-unobserved'; input='if (false) tools.exec_command({cmd:"fixture"});' }
        New-FixtureRow 'response_item' @{ type='custom_tool_call_output'; call_id='fixture-unobserved'; output='Script completed' }
        New-FixtureRow 'event_msg' @{ type='task_complete'; turn_id='fixture-turn'; last_agent_message='패키지 경로를 고친 뒤 다시 실행했습니다.' }
        New-FixtureRow 'token_usage_record' @{ response_id='fixture-response-1'; usage=(New-FixtureUsage 10); thread_token_usage=(New-FixtureUsage 10); model='fixture-model' }
        New-FixtureRow 'event_msg' @{ type='token_count'; info=@{ total_token_usage=(New-FixtureUsage 10); last_token_usage=(New-FixtureUsage 10) } }
        New-FixtureRow 'token_usage_record' @{ response_id='fixture-response-2'; usage=(New-FixtureUsage 20); thread_token_usage=@{ input_tokens=30; output_tokens=0; total_tokens=30; reasoning_output_tokens=0; cached_input_tokens=4; cache_write_input_tokens=0 } }
        New-FixtureRow 'token_usage_record' @{ response_id='fixture-response-2'; usage=(New-FixtureUsage 20) }
    )
    $future = @{ timestamp=[DateTimeOffset]::UtcNow.AddDays(1).ToString('o'); type='token_usage_record'; payload=@{response_id='future'; usage=(New-FixtureUsage 999)} } | ConvertTo-Json -Depth 10 -Compress
    $modern += $future
    [IO.File]::WriteAllLines($session1, [string[]]$modern)
    [IO.File]::WriteAllLines((Join-Path $sessions 'copy.jsonl'), [string[]]$modern)
    $legacy = @(
        New-FixtureRow 'session_meta' @{ id='fixture-legacy'; cwd=$subfolder }
        New-FixtureRow 'event_msg' @{ type='user_message'; message='두 번째 세션 원문' }
        New-FixtureRow 'event_msg' @{ type='token_count'; info=@{ total_token_usage=(New-FixtureUsage 4); last_token_usage=(New-FixtureUsage 4) } }
        New-FixtureRow 'event_msg' @{ type='token_count'; info=@{ total_token_usage=(New-FixtureUsage 7); last_token_usage=(New-FixtureUsage 3) } }
        New-FixtureRow 'event_msg' @{ type='token_count'; info=@{ total_token_usage=(New-FixtureUsage 7); last_token_usage=(New-FixtureUsage 3) } }
        '{"incomplete":'
    )
    [IO.File]::WriteAllLines($session2, [string[]]$legacy)
    foreach ($case in @(@{ name='sibling'; cwd=$other }, @{ name='nested'; cwd=$nested }, @{ name='mixed'; cwd=$project })) {
        $lines = @(
            New-FixtureRow 'session_meta' @{ id=$case.name; cwd=$case.cwd }
            New-FixtureRow 'turn_context' @{ cwd=$other; turn_id='foreign-turn'; model='foreign-model' }
            New-FixtureRow 'event_msg' @{type='user_message'; message='FOREIGN_PROJECT_MARKER' }
        )
        [IO.File]::WriteAllLines((Join-Path $sessions ($case.name + '.jsonl')), [string[]]$lines)
    }

    $outOfScopeBlocked = $false
    try { $null = & $collector -SessionsPath $other } catch { $outOfScopeBlocked = $true }
    Assert-Test ($outOfScopeBlocked -and -not (Test-StudyLocalInput '\\server\share\xyz' -Directory) -and
        -not (Test-StudyLocalInput ($session1 + ':alternate'))) '프로젝트 밖 대체 경로와 UNC 및 대체 데이터 스트림 거부'
    $foreign = @(
        New-FixtureRow 'session_meta' @{ id='otherwise-matching-transcript'; cwd=$project }
        New-FixtureRow 'event_msg' @{ type='user_message'; message='FORBIDDEN_LINK_MARKER' }
    )
    [IO.File]::WriteAllLines((Join-Path $other 'linked.jsonl'), [string[]]$foreign)
    try { $null = New-Item -Path $junction -ItemType Junction -Target $other }
    catch { Write-Output 'SKIP 연결 지점 생성 권한 없음' }
    if (Test-Path -LiteralPath $junction) {
        Assert-Test (-not (Test-StudyLocalInput $junction -Directory)) '로컬 연결 지점 거부'
    }
    $sources = @($sessions,$archived)
    $one = & $collector -SessionsPath $sources
    $reportDir = Join-Path $project 'study'
    $prompts = [IO.File]::ReadAllText((Join-Path $reportDir 'PROMPTS.md'))
    $report = [IO.File]::ReadAllText((Join-Path $reportDir 'REPORT.md'))
    $failures = [IO.File]::ReadAllText((Join-Path $reportDir 'FAILURES.md'))
    $state = [IO.File]::ReadAllText((Join-Path $reportDir 'state.local.json'))
    Assert-Test ($one.ArchivedSessions -eq 2 -and $one.SkippedLogs -eq 3 -and $one.IncompleteReads -eq 1 -and $state -notmatch 'FOREIGN_PROJECT_MARKER|private-context-fixture|FORBIDDEN_LINK_MARKER') '프로젝트·중첩 저장소·혼합 세션 분리 및 불완전 행 처리'
    Assert-Test ($one.Prompts -eq 2 -and $prompts.Contains("다시 해 주세요. 첫 줄.`n둘째 줄") -and $prompts.Contains('두 번째 세션 원문')) '사용자 프롬프트 원문과 줄바꿈 및 이벤트 중복 제거'
    $models = [IO.File]::ReadAllText((Join-Path $reportDir 'MODELS.md'))
    Assert-Test ($one.Models -eq 1 -and $one.Tools -eq 5 -and $one.InnerTools -eq 3 -and $models -match 'exec_command \(1회\)' -and
        $models -match 'write_stdin \(1회\)' -and $models -match 'apply_patch \(1회\)' -and $state -match 'medium') '상위·내부 도구 별도 집계, 대기 결과 연결, 반복 결과·실행 증거 없는 호출 제외'
    Assert-Test ($one.TotalTokens -eq 37 -and $one.CountedResponses -eq 2 -and $one.LegacySessions -eq 1 -and $one.UnreconciledSessions -eq 0) "개별 토큰 및 구형 누계 집계와 응답 중복 제외 (총 $($one.TotalTokens), 개별 $($one.CountedResponses), 누계 $($one.LegacySessions), 대사 이상 $($one.UnreconciledSessions))"
    Assert-Test ($state -notmatch 'synthetic-fake-value|fixture@example.test|Fixture-sensitive-output|010-9999-8888|fixture-cookie-secret|synthetic-bearer-fixture' -and $prompts -match '\[마스킹\]') '키·이메일·전화번호·쿠키·인증 헤더 마스킹 및 명령 출력 제외'
    Assert-Test ($one.ConfirmedErrors -eq 1 -and $one.FeedbackCandidates -eq 1 -and $failures -match '모듈을 찾지 못했다는 문구|패키지 경로') '실행 실패, 원인 단서, 사용자 피드백 후보 분리'
    Assert-Test ($report -match '발표 기준 7분' -and [regex]::Matches($report,'(?m)^## [1-8]\.').Count -eq 8 -and $report -match '기록 시스템 자체 테스트' -and
        $report -match '추가 비용 확인 불가' -and $failures -match '대화 맥락 검토 결과가 아직 없습니다') '7분 발표 범위, 비용 및 자동 후보를 확정으로 바꾸지 않는 동작'
    $two = & $collector -SessionsPath $sources
    Assert-Test ($two.TotalTokens -eq 37 -and $two.Prompts -eq 2 -and $two.InnerTools -eq $one.InnerTools) '재실행 집계 유지 및 기준 이후 응답 제외'
    [IO.File]::Delete($session2)
    $three = & $collector -SessionsPath $sources
    Assert-Test ($three.TotalTokens -eq 37 -and $three.Prompts -eq 2) '원본 일부가 사라져도 보관된 세션 유지'

    [IO.File]::WriteAllText((Join-Path $reportDir 'MASK.local.txt'), '첫 줄')
    $null = & $collector -SessionsPath $sources
    Assert-Test ([IO.File]::ReadAllText((Join-Path $reportDir 'PROMPTS.md')) -notmatch '첫 줄') '추가 마스킹 규칙을 보관 데이터에도 적용'
    $presentation = Join-Path $reportDir 'PRESENTATION.local.md'
    $focusKey = (Get-StudyKey 'fixture-current').Substring(0,12) + '/' + (Get-StudyKey 'fixture-turn').Substring(0,12)
    [IO.File]::WriteAllLines($presentation, [string[]]@('## 발표 개발 목적','검증 프로젝트','## 발표 대상 턴',$focusKey,'## 기록 시스템 턴',$focusKey,'123456789abc/abcdef123456','## 확인된 추가 비용','2026-12-18 / KRW 1000 / 테스트 결제 증빙'))
    $cases = Join-Path $reportDir 'CASES.local.md'
    [IO.File]::WriteAllText($cases, '가상 분류 검토. 후속 기능 추가는 새 요구로 판정했다. 확정 AI 활용 실패 사례 없음.')
    [IO.File]::WriteAllText((Join-Path $reportDir 'NOTES.md'), '참고 URL https://example.test/?signature=fixture-test-secret&ok=1')
    $audit = Join-Path $project 'scripts/Test-StudyPrivacy.ps1'
    $privacy = @(& $audit)
    $clean = Protect-StudyText 'https://example.test/?signature=fixture-test-secret&ok=1'
    $userPath = Protect-StudyText 'C:\Users\fixture-name\project'
    Assert-Test ($clean -notmatch 'fixture-test-secret' -and $clean -ceq (Protect-StudyText $clean) -and
        $userPath -eq 'C:\Users\[사용자 마스킹]\project' -and $userPath -ceq (Protect-StudyText $userPath) -and
        @($privacy | Where-Object { $_.File -eq 'NOTES.md' -and $_.CandidateFields -eq 1 }).Count -eq 1 -and
        (ConvertTo-Json -InputObject $privacy) -notmatch 'fixture-test-secret') 'URL 인증 쿼리 마스킹, 재적용 안정성과 내용 없는 개인정보 점검'
    $share = Join-Path $reportDir 'share'
    [void][IO.Directory]::CreateDirectory($share)
    [IO.File]::WriteAllText((Join-Path $share 'review.md'), '연락처 fixture-share@example.test')
    $review = @(& $audit -IncludeShare)
    Assert-Test (@($review | Where-Object { $_.File -eq 'study/share/review.md' -and $_.CandidateFields -eq 1 }).Count -eq 1 -and
        (ConvertTo-Json -InputObject $review) -notmatch 'fixture-share@example.test') '로컬 공유 초안 후보 검사와 원문 미출력'
    $oldState = [IO.File]::ReadAllText((Join-Path $reportDir 'state.local.json'))
    $render = & $collector -RenderOnly
    $costs = [IO.File]::ReadAllText((Join-Path $reportDir 'COSTS.md'))
    $report = [IO.File]::ReadAllText((Join-Path $reportDir 'REPORT.md'))
    Assert-Test ($costs -match 'KRW 1000' -and $costs -match '구독 결제 금액은 확인 불가' -and $report -match '검증 프로젝트' -and
        $report -match '발표 대상 작업 30 토큰' -and $report -match '기록 시스템 작업 확인 불가 토큰' -and $report -match '프로젝트 전체 37 토큰' -and
        $costs -match '사용량 확인 불가 턴 1개' -and $render.TotalTokens -eq 37 -and
        $oldState -ceq [IO.File]::ReadAllText((Join-Path $reportDir 'state.local.json')) -and
        [IO.File]::ReadAllText($cases).Contains('가상 분류 검토') -and
        [IO.File]::ReadAllText((Join-Path $reportDir 'FAILURES.md')).Contains('후속 기능 추가는 새 요구')) '범위별 토큰·비용·검토 근거 반영, 겹치는 턴 제외 및 원본 재수집 없는 렌더링'
    $summary = & $collector -TaskSummaryOnly
    $table = [regex]::Match($report, '(?s)### 작업별 관측 토큰.*?전체 관측 \| 37 \|').Value
    Assert-Test ($summary.development -eq 30 -and $summary.other -eq 7 -and $summary.total -eq 37 -and
        $null -eq $summary.notion -and $table -and $costs.Contains($table) -and
        [IO.File]::ReadAllText("$reportDir/WORK_LOG.md").Contains($table) -and
        $oldState -ceq [IO.File]::ReadAllText("$reportDir/state.local.json") -and
        (ConvertTo-Json $summary) -notmatch 'fixture|[a-f0-9]{12}/') '공통 작업별 표, 구형 누계 분리와 읽기 전용 요약'
    . "$PSScriptRoot/StudyLog.Report.ps1"
    $turns = @{}
    $questions = @('기존 AI 스터디 자동화 시스템 적용해 줘.', '개발', 'AI 스터디 보고서 정리해 줘.',
        'Notion 포트폴리오 만들어 줘.', 'AI 스터디 발표 자료 만들어 줘.', '발표와 보고서 만들어 줘.',
        'Notion 포트폴리오 만들어 줘.', 'AI 스터디 발표 자료 만들어 줘.', '관리 도구 수정')
    $prompts = @(for ($i=1; $i -le 9; $i++) {
        $turn = '{0:d12}' -f $i
        $turns["aabbccddeeff/$turn"] = @{values=(New-FixtureUsage $i); responses=1}
        @{kind='prompt';session='aabbccddeeff';turn=$turn;text=$questions[$i-1]}
    })
    $prompts += $prompts[7]
    $map = @{
        '발표 대상 턴'='aabbccddeeff/000000000002'
        '보고서 턴'="aabbccddeeff/000000000002`naabbccddeeff/000000000007"
        'Notion 턴'='aabbccddeeff/000000000007'
        '설치·유지보수 턴'="aabbccddeeff/000000000009`naabbccddeeff/000000000009"
    }
    $tasks = Get-StudyTasks @{turns=$turns; values=@{total_tokens=45}} $map $prompts @{cutoff=$now}
    $s = $tasks.summary
    Assert-Test ($s.setup -eq 10 -and $s.development -eq 2 -and $s.report -eq 3 -and $s.notion -eq 4 -and
        $s.presentation -eq 5 -and $s.other -eq 21 -and $tasks.details.Count -eq 9 -and $s.cutoff -eq (Format-StudyTime $now)) '다섯 작업 분류, 기존 개발 우선, 중복·충돌·복합 요청과 기준 시각'
    if ($RealLogs) {
        $real = & "$PSScriptRoot/Update-StudyLog.ps1" -Preview
        Assert-Test ($real.MatchedLogs -gt 0 -and $real.Prompts -gt 0 -and $real.Tools -gt 0 -and $real.Models -gt 0 -and $real.CountedResponses -gt 0) '실제 로컬 세션에서 프롬프트·도구·모델·응답별 토큰 추출'
    }
} finally {
    $link = Get-Item -LiteralPath $junction -Force -ErrorAction SilentlyContinue
    if ($link -and ($link.Attributes -band [IO.FileAttributes]::ReparsePoint)) { [IO.Directory]::Delete($junction) }
    if (Test-Path -LiteralPath $sandbox) {
        $resolved = (Resolve-Path -LiteralPath $sandbox).ProviderPath
        Assert-LocalStudyPath $root $resolved
        if ($resolved -eq $sandbox) { Remove-Item -LiteralPath $resolved -Recurse -Force }
    }
}
