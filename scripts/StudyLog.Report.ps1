function Get-StudyRecords($archive) {
    $seen = @{}
    foreach ($sessionKey in ($archive.sessions.Keys | Sort-Object)) {
        foreach ($key in ($archive.sessions[$sessionKey].records.Keys | Sort-Object)) {
            $r = $archive.sessions[$sessionKey].records[$key]
            if ($r.kind -in @('counter','usage')) { continue }
            $identity = if ($r.kind -in @('prompt','feedback','tool','inner_tool','final','command','error')) { $key } else { "$sessionKey|$key" }
            if ($seen.ContainsKey($identity)) { continue }
            $seen[$identity] = $true
            $record = @{}
            foreach ($property in $r.Keys) { $record[$property] = $r[$property] }
            $record.key = $key
            $record.session = $sessionKey.Substring(0, 12)
            [pscustomobject]$record
        }
    }
}

function Get-StudyUsage($archive) {
    $projectTotals = @{}
    $seen = @{}
    $turns = @{}
    $legacy = 0
    $unreconciled = 0
    $missing = 0
    $sources = @(
        foreach ($id in ($archive.sessions.Keys | Sort-Object)) {
            $session = $archive.sessions[$id]
            $counters = @($session.records.Values | Where-Object { $_.kind -eq 'counter' } | Sort-Object { $_.when }, { $_.seq })
            $responses = @($session.records.GetEnumerator() | Where-Object { $_.Value.kind -eq 'usage' })
            $reset = $false
            $latest = @{}
            foreach ($counter in $counters) {
                foreach ($f in $counter.values.Keys) {
                    if ($latest.ContainsKey($f) -and $latest[$f] -gt $counter.values[$f]) { $reset = $true }
                    $latest[$f] = $counter.values[$f]
                }
            }

            $sessionTotals = @{}
            $method = '확인 불가'
            $check = '비교할 누계 없음'
            $responseCount = 0
            if ($responses.Count) {
                $method = '응답별 사용량 합계'
                $rawSessionTotals = @{}
                foreach ($entry in $responses) {
                    foreach ($f in $entry.Value.values.Keys) { $rawSessionTotals[$f] += $entry.Value.values[$f] }
                    if ($seen.ContainsKey($entry.Key)) { continue }
                    $seen[$entry.Key] = $true
                    $responseCount++
                    $turnKey = "$($id.Substring(0,12))/$($entry.Value.turn)"
                    if (-not $turns.ContainsKey($turnKey)) { $turns[$turnKey] = @{ responses = 0; values = @{} } }
                    $turns[$turnKey].responses++
                    foreach ($f in $entry.Value.values.Keys) {
                        $sessionTotals[$f] += $entry.Value.values[$f]
                        $turns[$turnKey].values[$f] += $entry.Value.values[$f]
                    }
                }
                if ($latest.Count) {
                    $different = @($latest.Keys | Where-Object { -not $rawSessionTotals.ContainsKey($_) -or $rawSessionTotals[$_] -ne $latest[$_] })
                    if ($reset -or $different.Count) { $check = '누계 불일치 또는 초기화. 완전성 확인 불가'; $unreconciled++ }
                    else { $check = '기록된 누계와 응답별 합계 일치' }
                }
                if ($responseCount -lt $responses.Count) { $check += ' / 다른 세션과 중복된 응답 제외' }
            } elseif ($latest.Count -and -not $reset) {
                $method = '세션 누계 (구형 로그)'
                $check = '최종 누계만 포함. 개별 변경량과 중복 합산 없음'
                $legacy++
                $sessionTotals = $latest
            } else {
                $missing++
                if ($reset) { $check = '누계 초기화 감지. 안전한 합계 확인 불가'; $unreconciled++ }
            }
            foreach ($f in $sessionTotals.Keys) { $projectTotals[$f] += $sessionTotals[$f] }
            [pscustomobject]@{ session = $id.Substring(0,12); start = $session.start; method = $method; check = $check; values = $sessionTotals; responses = $responseCount }
        }
    )
    @{ values = $projectTotals; sessions = $sources; turns = $turns; legacy = $legacy; responses = $seen.Count; unreconciled = $unreconciled; missing = $missing }
}

function Get-StudyScopeUsage($turnUsage, [string[]]$keys) {
    $values = @{}
    $responses = 0
    $missing = 0
    foreach ($key in $keys) {
        $entry = $turnUsage[$key]
        if (-not $entry) { $missing++; continue }
        $responses += $entry.responses
        foreach ($field in $entry.values.Keys) { $values[$field] += $entry.values[$field] }
    }
    @{ values = $values; responses = $responses; missing = $missing }
}

function Get-StudyTurnKeys([string]$text) {
    ($text -split '\r?\n').Trim() | Where-Object { $_ -match '^[a-f0-9]{12}/[a-f0-9]{12}$' } | Sort-Object -Unique
}

$script:taskLabels = [ordered]@{
    setup='자동화 설치·유지보수'; development='프로젝트 개발'; report='보고서·작업 기록'
    notion='Notion 포트폴리오'; presentation='HTML 발표 제작 (기준 시각까지)'; other='기타·미분류'
}

function Get-StudyTasks($usage, $presentation, $records, $snapshot) {
    # Use only already deduplicated responses. The legacy system scope is a
    # cross-reference, not a category. Never infer development from missing tags.
    $headings = @{setup='설치·유지보수 턴'; report='보고서 턴'; notion='Notion 턴'; presentation='HTML 발표 턴'; other='기타 턴'}
    $assignments = @{}
    foreach ($task in $headings.Keys) {
        foreach ($key in (Get-StudyTurnKeys $presentation[$headings[$task]])) {
            $assignments[$key] = if ($assignments.ContainsKey($key)) { 'other' } else { $task }
        }
    }
    foreach ($key in (Get-StudyTurnKeys $presentation['발표 대상 턴'])) { $assignments[$key] = 'development' }

    # Old snapshots can contain just the single canonical request. No keyword matching.
    $requests = @{
        '기존 AI 스터디 자동화 시스템 적용해 줘'='setup'
        'AI 스터디 자동화 시스템 업데이트해 줘'='setup'
        'AI 스터디 자동화 시스템 설치 상태 확인해 줘'='setup'
        'AI 스터디 보고서 정리해 줘'='report'
        '이번 프로젝트의 작업 기록을 정리해 줘'='report'
        'Notion 포트폴리오 만들어 줘'='notion'
        'Notion 포트폴리오 갱신해 줘'='notion'
        'Notion 포트폴리오에 새 프로젝트 등록해 줘'='notion'
        'Notion 포트폴리오 자료만 준비해 줘'='notion'
        'AI 스터디 발표 자료 만들어 줘'='presentation'
    }
    $single = @{}
    foreach ($r in $records) {
        if ($r.kind -ne 'prompt' -or $r.turn -notmatch '^[a-f0-9]{12}$') { continue }
        $key = "$($r.session)/$($r.turn)"
        $single[$key] = if ($single.ContainsKey($key)) { 'other' } else { $requests[([string]$r.text).Trim().TrimEnd('.')] }
    }
    $data = [ordered]@{ cutoff=(Format-StudyTime $snapshot.cutoff); total=$usage.values.total_tokens }
    foreach ($task in $script:taskLabels.Keys) { $data[$task] = $null }
    $details = [Collections.Generic.List[string]]::new()
    $unknownTotal = $false
    foreach ($key in (@($usage.turns.Keys) + @($assignments.Keys) | Sort-Object -Unique)) {
        $task = $assignments[$key]
        $basis = '지정'
        if (!$task) { $task = $single[$key]; $basis = '단일 요청 일치' }
        if (!$task -or $task -eq 'other') { $task = 'other'; $basis = '기타·충돌·근거 부족' }
        $entry = $usage.turns[$key]
        $value = $entry.values.total_tokens
        if ($null -ne $value) { $data[$task] += [long]$value }
        else { $unknownTotal = $true }
        $details.Add("- $key / $($script:taskLabels[$task]) / $basis / $(if ($null -ne $value) { $value } else { '확인 불가' })")
    }
    foreach ($session in $usage.sessions) {
        if (!$session.responses -and $null -ne $session.values.total_tokens) { $data.other += [long]$session.values.total_tokens }
    }
    if ($null -ne $data.total -and $null -eq $data.other -and !$usage.missing -and !$unknownTotal) { $data.other = 0L }
    @{ summary=[pscustomobject]$data; details=$details.ToArray() }
}

function Format-StudyTaskRows($summary) {
    foreach ($task in $script:taskLabels.Keys) {
        $amount = if ($null -eq $summary.$task) { '확인 불가' } else { '{0:N0}' -f $summary.$task }
        ,@($script:taskLabels[$task], $amount)
    }
}

function Write-StudyFile([string]$root, [string]$path, [string]$body) {
    Assert-LocalStudyPath $root $path
    if ([IO.File]::Exists($path) -and [IO.File]::ReadAllText($path) -ceq $body) { return }
    $temp = Join-Path (Split-Path -Parent $path) ([Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllText($temp, $body, [Text.UTF8Encoding]::new($false))
        if ([IO.File]::Exists($path)) { [IO.File]::Replace($temp, $path, [NullString]::Value) }
        else { [IO.File]::Move($temp, $path) }
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}

function Format-StudyTime([string]$when) {
    if (-not $when) { return '확인 불가' }
    ([DateTimeOffset]$when).ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss zzz')
}

function Format-StudyInline([string]$value) {
    [Net.WebUtility]::HtmlEncode(($value -replace '[\r\n]+', ' ')).Replace('|', '&#124;')
}

function Format-StudyBlock([string]$value) {
    # The fence is longer than anything in the input, so multiline prompt text stays literal.
    $max = 2
    foreach ($match in [regex]::Matches($value, '\x60+')) { $max = [Math]::Max($max, $match.Length) }
    $fence = ([string][char]96) * ($max + 1)
    $fence + "text`n$value`n" + $fence
}

function Get-StudyChanges([string]$root) {
    if (-not (Get-Command git -ErrorAction SilentlyContinue) -or -not (Test-Path -LiteralPath (Join-Path $root '.git'))) { return }
    $lines = @(git --no-optional-locks -C $root -c core.quotePath=false -c core.fsmonitor=false status --porcelain=v1 --untracked-files=all --ignore-submodules=all 2>$null)
    if ($LASTEXITCODE -ne 0) { return }
    foreach ($line in $lines) {
        if ($line -match '^(.{2}) (.+)$') {
            [pscustomobject]@{ status = $matches[1]; path = Protect-StudyText $matches[2] }
        }
    }
}

function Format-StudyTokens($values, [string]$field) {
    if ($values.ContainsKey($field)) { return [string]$values[$field] }
    '확인 불가'
}

function Get-StudyPresentation([string]$path) {
    $sections = @{}
    if ([IO.File]::Exists($path)) {
        $source = [IO.File]::ReadAllText($path)
        foreach ($section in [regex]::Matches($source, '(?ms)^##[ \t]+([^\r\n]+)\r?\n(.*?)(?=^##[ \t]+|\z)')) {
            $sections[$section.Groups[1].Value.Trim()] = Protect-StudyText $section.Groups[2].Value.Trim()
        }
    }
    $sections
}

function Format-StudySection([string]$value, [string]$fallback) {
    if ([string]::IsNullOrWhiteSpace($value)) { return $fallback }
    Format-StudyBlock $value
}

function Write-StudyReports([string]$root, [string]$study, $records, $usage, $counts, [string]$notesPath, $changes, $changeHistory, [string]$presentationPath, [string]$casesPath, $snapshot) {
    $name = Format-StudyInline (Protect-StudyText (Split-Path -Leaf $root))
    $presentation = Get-StudyPresentation $presentationPath
    if (-not $presentation['발표 대상 턴']) {
        # Previously saved notes remain useful while the user assigns the new scope.
        foreach ($heading in @(@('발표 개발 목적','개발 목적'), @('발표 대상 AI 활용','작업 방법 및 과정'),
                @('발표 대상 결과물','결과물'), @('발표 대상에서 배운 점','배운 점 및 개선 방향'))) {
            if (-not $presentation[$heading[0]] -and $presentation[$heading[1]]) { $presentation[$heading[0]] = $presentation[$heading[1]] }
        }
    }
    $rows = @($records | Sort-Object when,session,turn,kind,key)
    $prompts = @($rows | Where-Object kind -eq 'prompt')
    $models = @($rows | Where-Object kind -eq 'model')
    $tools = @($rows | Where-Object kind -eq 'tool')
    $innerTools = @($rows | Where-Object kind -eq 'inner_tool')
    $commands = @($rows | Where-Object kind -eq 'command')
    $systemTests = @($commands | Where-Object testScope -eq 'system')
    $errors = @($rows | Where-Object kind -eq 'error')
    $feedback = @($rows | Where-Object kind -eq 'feedback')
    $closedTurns = @{}
    $finals = @(
        foreach ($r in $rows | Where-Object { $_.kind -eq 'close' -and $_.text }) {
            $closedTurns["$($r.session)|$($r.turn)"] = $true
            $r
        }
        foreach ($r in $rows | Where-Object { $_.kind -eq 'final' -and $_.text }) {
            if (-not $closedTurns.ContainsKey("$($r.session)|$($r.turn)")) { $r }
        }
    ) | Sort-Object when,session,turn
    $tech = @($commands | ForEach-Object { $_.tech } | Sort-Object -Unique)
    $toolNames = @($tools | Group-Object text | Sort-Object Name)
    $innerNames = @($innerTools | Group-Object text | Sort-Object Name)
    $scopeKeys = @(Get-StudyTurnKeys $presentation['발표 대상 턴'])
    $systemKeys = @(Get-StudyTurnKeys $presentation['기록 시스템 턴'] | Where-Object { $_ -notin $scopeKeys })
    $tasks = Get-StudyTasks $usage $presentation $rows $snapshot
    $taskTable = @('### 작업별 관측 토큰', '', '| 작업 | 토큰 |', '|---|---:|')
    foreach ($pair in (Format-StudyTaskRows $tasks.summary)) { $taskTable += "| $($pair[0]) | $($pair[1]) |" }
    $taskTable += @("| 전체 관측 | $(Format-StudyTokens $usage.values 'total_tokens') |", '',
        '발표 제작 중 수집한 값은 초기 구간만 포함합니다. 구형 누계는 기타에 포함하며 사용량 미상은 합계에서 빠집니다. 캐시·추론은 재합산하지 않습니다.',
        '청구 증빙이 없는 비용은 확인 불가입니다. 비용 근거는 COSTS.md를 참조하세요.', '')
    $focusRows = @($rows | Where-Object { "$($_.session)/$($_.turn)" -in $scopeKeys })
    $focusPrompts = @($focusRows | Where-Object kind -eq 'prompt' | Where-Object { $_.text -notmatch '(?s)^\s*# AGENTS\.md instructions.*<environment_context>' })
    $focusModels = @($focusRows | Where-Object kind -eq 'model')
    $focusTools = @($focusRows | Where-Object kind -eq 'tool' | Group-Object text | Sort-Object Name)
    $focusInner = @($focusRows | Where-Object kind -eq 'inner_tool' | Group-Object text | Sort-Object Name)
    $scopeUsage = Get-StudyScopeUsage $usage.turns $scopeKeys
    $systemUsage = Get-StudyScopeUsage $usage.turns $systemKeys
    $scopeNote = '기존 발표 대상과 기록 시스템은 지정 턴의 참고 소계입니다. 작업별 표에 다시 더하지 않습니다.'
    $toolNote = '상위 호출과 내부 호출은 별도 집계이며 두 수를 더해 총 도구 호출 수로 사용하지 않습니다. 내부 호출은 구조화된 결과 또는 파일 변경 이벤트와 연결되는 경우에만 기록합니다. 혼합 호출·가공된 출력 등 연결할 수 없는 기록은 집계에서 제외됩니다.'
    $sourceLabel = if ($snapshot.fixture) { '프로젝트 내부 대체 로그' } else { '이 프로젝트의 로컬 Codex 세션 및 보관된 누적 상태' }
    $snapshotNote = '로그 수집 기준 시각 ' + (Format-StudyTime $snapshot.cutoff) + ". 집계 범위는 $($sourceLabel)입니다. 기준 이후 이벤트는 다음 요청 시 반영합니다."

    $work = @("# $name 작업 기록", '', $snapshotNote, '') + $taskTable + @('시각은 PC 로컬 시간과 UTC 오프셋으로 표시합니다. 작업 과정은 세션 이벤트에서 가져옵니다.', '', '## 작업 시간순 기록', '')
    foreach ($r in $rows) {
        $detail = switch ($r.kind) {
            'prompt' { "사용자 프롬프트 $($r.key.Substring(7,12)). 원문은 PROMPTS.md에 있습니다." }
            'model' { "모델 $(Format-StudyInline $r.model), 추론 수준 $($r.effort)" }
            'tool' { "도구 $(Format-StudyInline $r.text) 호출" }
            'inner_tool' { "확인된 내부 도구 $(Format-StudyInline $r.text) 호출" }
            'command' { "명령 실행 $($r.tech -join ', ') / 상태 $($r.status) / 종료 코드 $(if ($null -eq $r.exit) { '확인 불가' } else { $r.exit })" }
            'patch' { "패치 요청에 포함된 경로 $(Format-StudyInline $r.path)" }
            'error' { $r.label }
            'feedback' { '사용자 수정·거부 후보. FAILURES.md 참조.' }
            'close' { 'Codex 턴 종료' }
        }
        if ($detail) { $work += "- $(Format-StudyTime $r.when) [$($r.session)/$($r.turn)] $detail" }
    }
    if (-not $rows.Count) { $work += '수집된 기록이 없습니다.' }
    $work += @('', '## 현재 Git 작업 트리 변경 파일', '')
    foreach ($change in $changes) { $work += "- $(Format-StudyInline $change.status) $(Format-StudyInline $change.path)" }
    if (-not $changes.Count) { $work += '표시할 작업 트리 변경이 없습니다. Git 조회가 불가능한 경우도 포함됩니다.' }
    $work += @('', '작업 트리 목록은 문서 생성 시점에 조회합니다. 타임라인의 패치 경로는 적용 성공 여부를 별도로 확인해야 합니다.')
    $work += @('', '## 누적 관측 변경 파일', '')
    foreach ($change in ($changeHistory | Sort-Object { $_.when }, { $_.path }, { $_.status })) {
        $work += "- $(Format-StudyTime $change.when) $(Format-StudyInline $change.status) $(Format-StudyInline $change.path)"
    }
    if (-not @($changeHistory).Count) { $work += '수집 시점에 관측한 변경 파일이 없습니다.' }

    $promptDoc = @("# $name 프롬프트", '', '출처는 Codex 사용자 메시지입니다. 마스킹한 부분은 대괄호로 표시됩니다.', '')
    foreach ($p in $prompts) {
        $promptDoc += @("## $(Format-StudyTime $p.when) / $($p.session) / $($p.key.Substring(7,12))", '', (Format-StudyBlock $p.text), '')
    }
    if (-not $prompts.Count) { $promptDoc += '수집된 사용자 프롬프트가 없습니다.' }

    $modelDoc = @("# $name 모델 및 도구", '', $snapshotNote, '', '## 모델 관측', '')
    foreach ($m in $models) { $modelDoc += "- $(Format-StudyTime $m.when) [$($m.session)/$($m.turn)] $(Format-StudyInline $m.model) / 추론 수준 $($m.effort)" }
    if (-not $models.Count) { $modelDoc += '확인 불가' }
    $modelDoc += @('', '## 상위 도구 호출', '')
    foreach ($group in $toolNames) { $modelDoc += "- $(Format-StudyInline $group.Name) ($($group.Count)회)" }
    if (-not $toolNames.Count) { $modelDoc += '확인 불가' }
    $modelDoc += @('', '## 확인된 내부 실행 도구 호출', '')
    foreach ($group in $innerNames) { $modelDoc += "- $(Format-StudyInline $group.Name) ($($group.Count)회)" }
    if (-not $innerNames.Count) { $modelDoc += '확인 가능한 호출 없음' }
    $modelDoc += @('', $toolNote)
    $modelDoc += @('', '## 명령에서 관측한 기술', '', $(if ($tech.Count) { $tech -join ', ' } else { '확인 불가' }))

    $failureDoc = @("# $name 실패 및 수정 요청", '', $snapshotNote, '', '## 검토한 AI 활용 사례', '')
    $cases = if ([IO.File]::Exists($casesPath)) { Protect-StudyText ([IO.File]::ReadAllText($casesPath)) }
    if ($cases -and $cases.Trim()) {
        $failureDoc += @('최초 요청부터 검증까지 확인한 내용은 [CASES.local.md](CASES.local.md)에 있습니다.', '', (Format-StudyBlock $cases.Trim()))
    } else { $failureDoc += '대화 맥락 검토 결과가 아직 없습니다. 아래 후보만으로는 실패를 확정할 수 없습니다.' }
    $failureDoc += @('', '## 기술적 실행 오류 또는 중단', '')
    foreach ($r in $errors) { $failureDoc += "- $(Format-StudyTime $r.when) [$($r.session)/$($r.turn)] $($r.label)" }
    if (-not $errors.Count) { $failureDoc += '기록된 오류를 발견하지 못했습니다.' }
    $failureDoc += @('', '## 사용자 피드백 검색 단서', '', '자동 검색 단서입니다. 새 요구, 방향 변경, 실제 실패 여부는 최초 요청과 후속 대화 및 결과를 비교해 판정합니다.')
    foreach ($r in $feedback) { $failureDoc += "- $(Format-StudyTime $r.when) [$($r.session)/$($r.turn)] PROMPTS.md의 $($r.prompt.Substring(7,12)) 참조. 문구 패턴에 따른 추정입니다." }
    if (-not $feedback.Count) { $failureDoc += '후보를 발견하지 못했습니다.' }
    $failureDoc += @('', '## 원인과 해결 과정', '', '오류와 이후 변경 사이의 인과관계는 자동으로 확정할 수 없습니다. WORK_LOG.md의 같은 턴과 아래 보충 기록을 참고하세요.')
    $errorTurns = @{}
    foreach ($errorRow in $errors) { $errorTurns["$($errorRow.session)|$($errorRow.turn)"] = $true }
    $errorExplanations = @($finals | Where-Object { $errorTurns.ContainsKey("$($_.session)|$($_.turn)") } | Select-Object -Last 12)
    foreach ($f in $errorExplanations) {
        $excerpt = if ($f.text.Length -gt 1500) { $f.text.Substring(0,1500) + ' …' } else { $f.text }
        $failureDoc += @('', "### $(Format-StudyTime $f.when) [$($f.session)/$($f.turn)] Codex 종료 메시지 발췌", '', (Format-StudyBlock $excerpt))
    }

    $costDoc = @("# $name 토큰 및 비용", '', $snapshotNote, '', '## ChatGPT Plus 구독료', '', (Format-StudySection $presentation['확인된 Plus 구독료'] '실제 구독 결제 금액은 확인 불가입니다.'), '', '## 프로젝트별 추가 청구', '', (Format-StudySection $presentation['확인된 추가 비용'] '프로젝트별 추가 청구 금액은 확인 불가입니다.'), '', '금액을 적은 경우 출처는 사용자가 확인한 결제 내역입니다. 토큰은 금액으로 환산하지 않습니다.', '', '## 프로젝트 전체 관측 토큰', '')
    $fieldLabels = [ordered]@{ input_tokens='입력'; output_tokens='출력'; cached_input_tokens='캐시된 입력'; cache_write_input_tokens='캐시 쓰기 입력'; reasoning_output_tokens='추론 출력'; total_tokens='총합' }
    foreach ($field in $fieldLabels.Keys) { $costDoc += "- $($fieldLabels[$field]) $(Format-StudyTokens $usage.values $field)" }
    $costDoc += @('', "개별 응답 $($usage.responses)건, 구형 누계 세션 $($usage.legacy)개, 사용량 확인 불가 세션 $($usage.missing)개, 누계 대사 이상 세션 $($usage.unreconciled)개.", '값이 있는 기록만 집계합니다. 입력·출력의 세부 지표인 캐시·추론 토큰은 총합에 다시 더하지 않습니다.', '', '## 작업 범위별 관측 토큰', '', $scopeNote, '')
    foreach ($scope in @(@{title='발표 대상 작업'; keys=$scopeKeys; usage=$scopeUsage}, @{title='기록 시스템 작업'; keys=$systemKeys; usage=$systemUsage})) {
        $parts = foreach ($f in $fieldLabels.Keys) { "$($fieldLabels[$f]) $(Format-StudyTokens $scope.usage.values $f)" }
        $costDoc += "- $($scope.title) / 지정 턴 $($scope.keys.Count)개, 응답 $($scope.usage.responses)건, 사용량 확인 불가 턴 $($scope.usage.missing)개 / $($parts -join ', ')"
        foreach ($key in $scope.keys) {
            $entry = $usage.turns[$key]
            $costDoc += "  - $key / 총 $(if ($entry) { Format-StudyTokens $entry.values 'total_tokens' } else { '확인 불가' })"
        }
    }
    $costDoc += @('') + $taskTable + @('### 턴별 분류 근거', '') + $tasks.details
    $costDoc += @('', '## 세션별 집계 근거', '')
    foreach ($s in $usage.sessions) {
        $parts = foreach ($f in $fieldLabels.Keys) { "$($fieldLabels[$f]) $(Format-StudyTokens $s.values $f)" }
        $costDoc += "- $($s.session) ($(Format-StudyTime $s.start)) / $($s.method) / $($s.check) / $($parts -join ', ')"
    }

    $report = @("# $name AI 스터디 발표 보고서", '', '발표 기준 7분. 괄호 안의 시간에 맞춰 설명하고, 질문이 있으면 상세 작업 기록을 참고하세요.', '', $snapshotNote, '', '## 1. 프로젝트 개요 및 개발 목적 (45초)', '', "- 프로젝트 누적 세션 $($counts.ArchivedSessions)개, 프롬프트 $($prompts.Count)건")
    $dated = @($rows | Where-Object when)
    if ($dated.Count) { $report += "- 관측 작업 기간 $(Format-StudyTime $dated[0].when)부터 $(Format-StudyTime $dated[-1].when)까지" }
    $report += @('', (Format-StudySection $presentation['발표 주제'] '발표 대상 작업은 확인 불가입니다.'), '', (Format-StudySection $presentation['발표 개발 목적'] '발표 개발 목적 확인 불가'), '', '## 2. 사용한 AI 모델과 도구 (45초)', '')
    $modelDetails = @($focusModels | ForEach-Object { "$(Format-StudyInline $_.model) / 추론 수준 $($_.effort)" } | Sort-Object -Unique)
    $report += "- 발표 대상 모델 $(if ($modelDetails.Count) { $modelDetails -join ', ' } else { '확인 불가' })"
    $report += "- 상위 호출 $(if ($focusTools.Count) { ($focusTools | ForEach-Object { "$(Format-StudyInline $_.Name) $($_.Count)회" }) -join ', ' } else { '확인 불가' })"
    $report += "- 확인된 내부 호출 $(if ($focusInner.Count) { ($focusInner | ForEach-Object { "$(Format-StudyInline $_.Name) $($_.Count)회" }) -join ', ' } else { '확인 가능한 호출 없음' })"
    $report += @('', $toolNote, '프로젝트 전체 집계는 [MODELS.md](MODELS.md)에 있습니다.', '', '## 3. AI 활용 방법 및 개발 과정 (1분 15초)', '', (Format-StudySection $presentation['발표 대상 AI 활용'] '검증된 과정 요약은 확인 불가입니다.'), '', '프로젝트 전체 과정과 Git 변경 목록은 [WORK_LOG.md](WORK_LOG.md)에 있습니다.', '', '## 4. 실제 사용한 주요 프롬프트 (45초)', '')
    foreach ($p in ($focusPrompts | Select-Object -Last 2)) {
        $excerpt = if ($p.text.Length -gt 450) { $p.text.Substring(0,450) + ' …' } else { $p.text }
        $report += @("### $(Format-StudyTime $p.when)", '', (Format-StudyBlock $excerpt), '')
    }
    if (-not $focusPrompts.Count) { $report += '발표 대상의 실제 사용자 프롬프트 확인 불가' }
    $report += @('마스킹을 적용한 전체 프롬프트는 [PROMPTS.md](PROMPTS.md)에 있습니다.', '', '## 5. 토큰 사용량 및 발생 비용 (45초)', '')
    $report += $taskTable
    $report += '### 기존 지정 범위 (참고)'
    $report += "- 프로젝트 전체 $(Format-StudyTokens $usage.values 'total_tokens') 토큰"
    $report += "- 발표 대상 작업 $(Format-StudyTokens $scopeUsage.values 'total_tokens') 토큰 / 지정 턴 $($scopeKeys.Count)개"
    $report += "- 기록 시스템 작업 $(Format-StudyTokens $systemUsage.values 'total_tokens') 토큰 / 지정 턴 $($systemKeys.Count)개"
    $report += @('', $scopeNote, '', 'ChatGPT Plus 구독료', '', (Format-StudySection $presentation['확인된 Plus 구독료'] '확인 불가'), '', '프로젝트별 추가 비용', '', (Format-StudySection $presentation['확인된 추가 비용'] '프로젝트별 추가 비용 확인 불가'), '', '입력·출력·캐시·추론 세부 내역과 비용 근거는 [COSTS.md](COSTS.md)에 있습니다.', '', '## 6. AI 활용 실패 사례 및 해결 과정 (1분)', '', (Format-StudySection $presentation['AI 활용 사례 요약'] '대화 맥락 검토 결과 확인 불가.'), '', '### 기술적 시행착오', '', (Format-StudySection $presentation['발표 대상 기술 문제'] '발표 대상의 기술적 시행착오 확인 불가.'), '', '프로젝트 전체 후보와 기술 오류는 [FAILURES.md](FAILURES.md)에 있습니다.', '', '## 7. 최종 결과물 (1분)', '', (Format-StudySection $presentation['발표 대상 결과물'] '발표 대상 결과물 확인 불가.'), '', '### 개발 결과물 테스트', '', (Format-StudySection $presentation['결과물 테스트'] '개발 결과물의 검증 결과 확인 불가.'), '', '### 기록 시스템 자체 테스트', '')
    $latestSystemTest = $systemTests | Select-Object -Last 1
    if ($latestSystemTest) {
        $report += "- $(Format-StudyTime $latestSystemTest.when) [$($latestSystemTest.session)/$($latestSystemTest.turn)] Test-StudyLog.ps1 / 명령 상태 $($latestSystemTest.status) / 종료 코드 $(if ($null -eq $latestSystemTest.exit) { '확인 불가' } else { $latestSystemTest.exit })"
    } else { $report += '기록 시스템 자체 테스트 기록 확인 불가.' }
    $report += @('', '### 결과물 폴더', '')
    $resultsPath = Join-Path $root 'results'
    Assert-LocalStudyPath $root $resultsPath
    $outputs = @(
        if ([IO.Directory]::Exists($resultsPath)) {
            Get-ChildItem -LiteralPath $resultsPath -Force | Where-Object { $_.Name -ne 'README.md' -and -not ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) }
        }
    )
    foreach ($output in $outputs) { $report += "- results/$(Format-StudyInline (Protect-StudyText $output.Name))" }
    if (-not $outputs.Count) { $report += 'results/에 등록된 결과 파일이 없습니다.' }
    $report += @('', '### 발표 근거 및 시각 자료', '', (Format-StudySection $presentation['발표 자료 근거'] '발표에 쓸 시각 자료와 수정 전후 근거 확인 불가.'))
    $report += @('', '## 8. 배운 점 및 개선 방향 (45초)', '', (Format-StudySection $presentation['발표 대상에서 배운 점'] '확인 불가. 실제 경험에 근거해 추가할 수 있습니다.'))
    $work += @('', '## 최근 Codex 종료 메시지', '', '아래 발췌는 세션에 기록된 설명입니다. 테스트 실행 기록과 함께 읽어 주세요.', '')
    foreach ($f in ($finals | Select-Object -Last 3)) {
        $excerpt = if ($f.text.Length -gt 1500) { $f.text.Substring(0,1500) + ' …' } else { $f.text }
        $work += @("### $(Format-StudyTime $f.when)", '', (Format-StudyBlock $excerpt), '')
    }
    if (-not @($finals).Count) { $work += '아직 수집된 종료 메시지가 없습니다.' }

    if ([IO.File]::Exists($notesPath)) {
        $notes = Protect-StudyText ([IO.File]::ReadAllText($notesPath))
        if ($notes.Trim()) {
            $block = @('', '## 보충 기록 (사용자·Codex 작성)', '', (Format-StudyBlock $notes))
            $failureDoc += $block
            $work += $block
        }
    }

    $docs = [ordered]@{ 'WORK_LOG.md'=$work; 'PROMPTS.md'=$promptDoc; 'MODELS.md'=$modelDoc; 'FAILURES.md'=$failureDoc; 'COSTS.md'=$costDoc; 'REPORT.md'=$report }
    foreach ($file in $docs.Keys) { Write-StudyFile $root (Join-Path $study $file) (($docs[$file] -join "`n") + "`n") }
}
