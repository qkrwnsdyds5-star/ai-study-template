function ConvertTo-StudyMap($value) {
    if ($value -is [System.Management.Automation.PSCustomObject]) {
        $map = @{}
        foreach ($property in $value.PSObject.Properties) { $map[$property.Name] = ConvertTo-StudyMap $property.Value }
        return $map
    }
    if ($value -is [array]) { return ,@(foreach ($element in $value) { ConvertTo-StudyMap $element }) }
    return ,$value
}

function Read-StudyJson([string]$text) {
    if ($PSVersionTable.PSVersion.Major -ge 6) {
        return (ConvertFrom-Json -InputObject $text -AsHashtable -ErrorAction Stop)
    }
    ConvertTo-StudyMap (ConvertFrom-Json -InputObject $text -ErrorAction Stop)
}

function Get-StudyKey([string]$text) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($text))).Replace('-', '').ToLowerInvariant() }
    finally { $sha.Dispose() }
}

function Get-StudyPath([string]$path) {
    [IO.Path]::GetFullPath($path).TrimEnd('\', '/')
}

function Test-StudyLocalInput([string]$path, [switch]$Directory) {
    # Reject UNC, provider paths, device paths and NTFS alternate streams before filesystem access.
    if ($path -notmatch '^[a-z]:[\\/][^:]*$') { return $false }
    try {
        $full = Get-StudyPath $path
        $drive = [IO.Path]::GetPathRoot($full)
        if ([IO.DriveInfo]::new($drive).DriveType -ne [IO.DriveType]::Fixed) { return $false }
        $current = $drive
        $parts = @($full.Substring($drive.Length) -split '[\\/]')
        for ($i = 0; $i -lt $parts.Count; $i++) {
            $current = [IO.Path]::Combine($current, $parts[$i])
            $attributes = [IO.File]::GetAttributes($current)
            if ($attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
            $isDirectory = [bool]($attributes -band [IO.FileAttributes]::Directory)
            if ($isDirectory -ne ($Directory.IsPresent -or $i -lt $parts.Count - 1)) { return $false }
        }
        return $true
    } catch { return $false }
}

function Get-StudyTranscriptFiles([string]$source) {
    if (-not (Test-StudyLocalInput $source -Directory)) { return }
    $pending = [Collections.Generic.Stack[string]]::new()
    $pending.Push($source)
    while ($pending.Count) {
        $folder = $pending.Pop()
        if (-not (Test-StudyLocalInput $folder -Directory)) { continue }
        foreach ($entry in (Get-ChildItem -LiteralPath $folder -Force -ErrorAction SilentlyContinue)) {
            if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            if ($entry.PSIsContainer) { $pending.Push($entry.FullName) }
            elseif ($entry.Extension -eq '.jsonl') { $entry.FullName }
        }
    }
}

function Assert-LocalStudyPath([string]$root, [string]$path) {
    $current = Get-StudyPath $path
    if (-not $current.StartsWith($root + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw '프로젝트 경로 밖에 기록할 수 없습니다.'
    }
    while ($current -ne $root) {
        $item = Get-Item -LiteralPath $current -Force -ErrorAction SilentlyContinue
        if ($item -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw '기록 경로가 심볼릭 링크 또는 연결 지점입니다.'
        }
        $current = Split-Path -Parent $current
    }
}

function Test-StudyCwd([string]$cwd, [string]$root) {
    if (-not $cwd -or -not [IO.Path]::IsPathRooted($cwd)) { return $false }
    try { $dir = Get-StudyPath $cwd } catch { return $false }
    if ($dir -eq $root) { return $true }
    if (-not $dir.StartsWith($root + '\', [StringComparison]::OrdinalIgnoreCase)) { return $false }
    if (-not (Test-StudyLocalInput $dir -Directory)) { return $false }
    while ($dir -ne $root) {
        $entry = Get-Item -LiteralPath $dir -Force -ErrorAction SilentlyContinue
        if (-not $entry -or -not $entry.PSIsContainer -or ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
            (Test-Path -LiteralPath (Join-Path $dir '.git')) -or
            (Test-Path -LiteralPath (Join-Path $dir 'study/INSTALL.local.json'))) { return $false }
        $dir = Split-Path -Parent $dir
    }
    return $true
}

function Get-StudyInstallation([string]$root) {
    $stamp = Join-Path $root 'study/INSTALL.local.json'
    Assert-LocalStudyPath $root $stamp
    if (![IO.File]::Exists($stamp)) { return }
    if (!(Test-StudyLocalInput $stamp)) { throw 'Unsafe project installation path.' }
    $info = Read-StudyJson ([IO.File]::ReadAllText($stamp))
    if ($info.schema -ne 1 -or $info.projectId -notmatch '^[a-f0-9]{32}$' -or
        $info.rootHash -ne (Get-StudyKey $root.ToLowerInvariant())) {
        throw 'Installation belongs to a different path or is invalid. Review local records.'
    }
    $info
}

function Protect-StudyText([string]$text) {
    if (-not $text) { return $text }
    foreach ($literal in $script:literalMasks) {
        $text = [regex]::Replace($text, [regex]::Escape($literal), '[마스킹]', 'IgnoreCase')
    }
    $text = [regex]::Replace($text, '(?i)([?&](?:access_token|id_token|refresh_token|api[-_]?key|key|sig|signature|password)=)([^&#\s\[\])>"'']+)', '$1[마스킹]')
    $text = [regex]::Replace($text, '(?i)\b(?:AIza[a-z0-9_-]{35}|sbp_[a-f0-9]{40}|glpat-[a-z0-9_-]{15,}|npm_[a-z0-9]{24,})\b', '[인증정보 마스킹]')
    $text = [regex]::Replace($text, '(?is)-----BEGIN [^-\r\n]*PRIVATE KEY-----.*?(?:-----END [^-\r\n]*PRIVATE KEY-----|$)', '[개인 키 마스킹]')
    $text = [regex]::Replace($text, '(?im)(\b(?:set-cookie|cookie|authorization|x-api-key)\s*[:=]\s*)[^\r\n]+', '$1[마스킹]')
    $text = [regex]::Replace($text, '(?i)(\b(?:bearer|basic) +)[a-z0-9+/=_.-]{8,}', '$1[마스킹]')
    $text = [regex]::Replace($text, '(?i)((?:[\w.-]*(?:password|passwd|api[_ -]?key|secret|token|credential)[\w.-]*|비밀번호|인증[ _-]?토큰|전화번호|이름|성명|계좌번호|주민등록번호|주소)["'']?[^\S\r\n]*[:=][^\S\r\n]*)(?:"[^"\r\n]*"|''[^''\r\n]*''|[^\s&,;\x60<>()\[\]]+)', '$1[마스킹]')
    $text = [regex]::Replace($text, '(?im)((?:^|[\s"''])\s*(?:이름|성명|주소|계좌번호|비밀번호|개인정보)\s*[:=]\s*)[^\r\n]+', '$1[마스킹]')
    $text = [regex]::Replace($text, '(?i)\b(?:sk-(?:proj-|live-|test-)?[a-z0-9_-]{12,}|(?:gh[pousr]_|github_pat_|xox[baprs]-|ntn_)[a-z0-9_-]{12,}|(?:AKIA|ASIA)[A-Z0-9]{16}|eyJ[a-z0-9_-]{6,}\.[a-z0-9_-]{6,}\.[a-z0-9_-]{6,})', '[인증정보 마스킹]')
    $text = [regex]::Replace($text, '(?i)([a-z][a-z0-9+.-]*://)[^/\s:@]+:[^@\s/]+@', '$1[인증정보 마스킹]@')
    $text = [regex]::Replace($text, '(?i)[a-z0-9.!#$%&''*+/=?^_\x60{|}~-]+@[a-z0-9-]+(?:\.[a-z0-9-]+)+', '[이메일 마스킹]')
    $text = [regex]::Replace($text, '(?<!\d)(?:\d{6}[- ]?[1-8]\d{6}|(?:\+82[- .]?(?:0)?)?(?:010|011|016|017|018|019)[- .]?\d{3,4}[- .]?\d{4}|0(?:2|[3-6][1-5])[- .]\d{3,4}[- .]\d{4})(?!\d)', '[개인번호 마스킹]')
    $text = [regex]::Replace($text, '(?i)([a-z]:[\\/]Users[\\/])\[사용자 마스킹\](?: 마스킹\])+', '$1[사용자 마스킹]')
    $text = [regex]::Replace($text, '(?i)([a-z]:[\\/]Users[\\/])(?!\[사용자 마스킹\])[^\\/\s"''<>]+', '$1[사용자 마스킹]')
    $text
}

function Get-StudyTime($value) {
    if (-not $value) { return '' }
    try { ([DateTimeOffset]$value).ToUniversalTime().ToString('o') }
    catch { '' }
}

function Get-StudyUsageFields($values) {
    $filtered = @{}
    foreach ($field in $script:usageFields) {
        $value = if ($values -is [Collections.IDictionary]) { $values[$field] }
        if (($value -is [int] -or $value -is [long]) -and $value -ge 0) { $filtered[$field] = [long]$value }
    }
    $filtered
}

$script:usageFields = @('input_tokens','output_tokens','cached_input_tokens','cache_write_input_tokens','reasoning_output_tokens','total_tokens')

function Get-StudyTextParts($parts) {
    @($parts | ForEach-Object {
        if ($_ -is [string]) { $_ }
        elseif ($_.type -in @('input_text', 'output_text', 'text') -and $_.text -is [string]) { $_.text }
    }) -join "`n"
}

function Add-StudyPrompt($records, [string]$key, [string]$when, [string]$turn, [string]$text) {
    if (-not $text -or $text.Trim() -match '(?s)^<environment_context>.*</environment_context>$') { return }
    $records[$key] = @{ kind = 'prompt'; when = $when; turn = $turn; text = Protect-StudyText $text }
    if ($text -match '(?i)다시\s*(해|만들|작성|시도)|수정해|고쳐|잘못|틀렸|빠졌|마음에\s*안|원한\s*게\s*아니|그게\s*아니|거부|누락|incorrect|wrong|redo|try again|please fix|not what i (asked|wanted)') {
        $records["feedback-$key"] = @{ kind = 'feedback'; when = $when; turn = $turn; prompt = $key }
    }
}

function Add-StudyModel($records, [string]$when, [string]$turn, $model, $effort) {
    if ($model -isnot [string] -or $model -notmatch '^[a-z0-9][a-z0-9._:-]{0,90}$') { $model = '확인 불가' }
    if ($effort -notin @('none','minimal','low','medium','high','xhigh','max')) { $effort = '확인 불가' }
    $key = 'model-' + (Get-StudyKey "$turn|$model|$effort")
    if (-not $records.ContainsKey($key)) {
        $records[$key] = @{ kind = 'model'; when = $when; turn = $turn; model = Protect-StudyText $model; effort = $effort }
    }
}

function Add-StudyCommand($records, [string]$key, [string]$when, [string]$turn, $entry) {
    $command = @($entry.command) -join ' '
    # Store a controlled vocabulary of technologies and tests. Full commands and stdout can contain credentials.
    $tech = @([regex]::Matches($command, '(?i)(?<![\w.-])(git|pwsh|powershell(?:\.exe)?|node|npm|npx|pnpm|yarn|bun|python3?|pytest|dotnet|cargo|go|make|cmake|ruff|eslint|vitest|jest|playwright|rg|Get-Content|Get-ChildItem|ConvertFrom-Json)(?![\w.-])') | ForEach-Object { $_.Value.ToLowerInvariant() } | Sort-Object -Unique)
    $testPattern = '(?i)\b(?:npm|pnpm|yarn|bun|dotnet|cargo|go)\s+(?:run\s+)?test\b|\b(?:pytest|vitest|jest|Invoke-Pester)\b|\bplaywright\s+test\b|\bTest-StudyLog\.ps1\b'
    # Prefer a completed child status. A test keyword inside a compound script proves less.
    $isTest = $false
    foreach ($part in @($entry.parsed_cmd)) {
        if ($part.cmd -match $testPattern) { $isTest = $true }
    }
    if ($command -match $testPattern) { $isTest = $true }
    $exitCode = $null
    if ($entry.exit_code -is [int] -or $entry.exit_code -is [long]) { $exitCode = $entry.exit_code }
    $status = if ($entry.status -in @('completed','failed','declined','interrupted','inProgress')) { $entry.status } else { '확인 불가' }
    $testScope = if ($command -match '(?i)\bTest-StudyLog\.ps1\b') { 'system' } else { '' }
    $records[$key] = @{ kind = 'command'; when = $when; turn = $turn; tech = $tech; test = $isTest; testScope = $testScope; exit = $exitCode; status = $status }
    if (($null -ne $exitCode -and $exitCode -ne 0) -or $status -in @('failed','declined','interrupted')) {
        $category = switch -Regex ([string]$entry.aggregated_output) {
            '(?im)access (?:is )?denied|permission denied|액세스가 거부' { '권한 거부 문구'; break }
            '(?im)commandnotfoundexception|command not found|not recognized as (?:the name|an internal)' { '명령을 찾지 못했다는 문구'; break }
            '(?im)modulenotfounderror|cannot find module' { '모듈을 찾지 못했다는 문구'; break }
            '(?im)timed out|timeout expired' { '시간 초과 문구'; break }
        }
        $label = "명령 실행 상태 $status, 종료 코드 $(if ($null -eq $exitCode) { '확인 불가' } else { $exitCode })"
        if ($category) { $label += " / 출력에서 $category 감지" }
        $records["error-$key"] = @{ kind = 'error'; when = $when; turn = $turn; label = $label }
    }
}

function Add-StudyInnerTools($records, $parent) {
    $shellNames = @($parent.names | Where-Object { $_ -in 'exec_command','write_stdin' })
    $names = @()
    if ($shellNames.Count -and $parent.shell.Count -le $shellNames.Count) {
        $unique = @($shellNames | Sort-Object -Unique)
        if ($unique.Count -eq 1) {
            $names += @($parent.shell.Keys | ForEach-Object { $unique[0] })
        } elseif ($parent.orderedBatch -and $parent.shell.Count -eq $shellNames.Count) {
            $names += $shellNames
        }
    }
    if ($parent.patchResult -and $parent.fileChanges.Count -eq 1 -and @($parent.names | Where-Object { $_ -eq 'apply_patch' }).Count -eq 1) {
        $names += 'apply_patch'
    }
    $ordinals = @{}
    foreach ($name in $names) {
        $ordinals[$name]++
        $records["inner-$($parent.key)-$name-$($ordinals[$name])"] = @{ kind = 'inner_tool'; turn = $parent.turn; when = $parent.when; text = $name }
    }
}

function Read-StudySession([string]$path, [string]$root, [datetimeoffset]$cutoff = [datetimeoffset]::MaxValue) {
    if (-not (Test-StudyLocalInput $path)) { return }
    $stream = [IO.File]::Open($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
    $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::UTF8)
    try {
        $first = $reader.ReadLine()
        if (-not $first) { return }
        try { $meta = Read-StudyJson $first } catch { return }
        if ($meta.type -ne 'session_meta' -or -not (Test-StudyCwd $meta.payload.cwd $root)) { return }

        $m = $meta.payload
        $sessionId = if ($m.id) { [string]$m.id } else { [string]$m.session_id }
        if (-not $sessionId) { return }
        # Forks and subagents can carry copied history. Attribute only primary sessions.
        if ($m.parent_thread_id -or $m.forked_from_id -or
            $m.source -is [Collections.IDictionary] -or "$($m.thread_source) $($m.source)" -match '(?i)fork|subagent') { return }
        $records = @{}
        $fallback = [Collections.Generic.List[object]]::new()
        $responsePromptTurns = @{}
        $turn = 'unknown'
        $turnModels = @{}
        $wrappers = @{}
        $waits = @{}
        $cells = @{}
        $activeWrapper = $null
        $lineNo = 1
        $incomplete = $false

        while (-not $reader.EndOfStream) {
            $lineNo++
            $line = $reader.ReadLine()
            if ([string]::IsNullOrWhiteSpace($line)) { continue }
            try { $row = Read-StudyJson $line } catch { $incomplete = $true; break }
            $p = $row.payload
            if ($p -isnot [Collections.IDictionary]) { continue }
            if ($p.thread_id -and $p.thread_id -ne $sessionId -and $p.thread_id -ne $m.session_id) { continue }
            $when = Get-StudyTime $row.timestamp
            if ($when -and ([datetimeoffset]$when) -gt $cutoff) { continue }
            $kind = "$($row.type)/$($p.type)"
            if ($kind -in @('turn_context/', 'event_msg/task_started', 'event_msg/turn_started') -and $p.turn_id) {
                $turn = (Get-StudyKey ([string]$p.turn_id)).Substring(0,12)
            }
            $eventTurn = if ($p.turn_id) { (Get-StudyKey ([string]$p.turn_id)).Substring(0,12) } else { $turn }

            switch ($kind) {
                'turn_context/' {
                    if ($p.cwd -and -not (Test-StudyCwd $p.cwd $root)) { return }
                    $effort = if ($p.effort) { $p.effort } else { $p.reasoning_effort }
                    $turnModels[$eventTurn] = @{ model = $p.model; effort = $effort }
                    Add-StudyModel $records $when $eventTurn $p.model $effort
                }
                'response_item/message' {
                    if ($p.role -eq 'user') {
                        $msg = Get-StudyTextParts $p.content
                        if ($msg -and $msg.Trim() -notmatch '(?s)^<environment_context>.*</environment_context>$') {
                            $identity = if ($p.id) { [string]$p.id } else { "$sessionId|$lineNo" }
                            Add-StudyPrompt $records ('prompt-' + (Get-StudyKey $identity)) $when $eventTurn $msg
                            $responsePromptTurns[$eventTurn] = $true
                        }
                    } elseif ($p.role -eq 'assistant' -and $p.phase -in @('final_answer','final')) {
                        $identity = if ($p.id) { [string]$p.id } else { "$sessionId|$lineNo" }
                        $records['final-' + (Get-StudyKey $identity)] = @{ kind = 'final'; when = $when; turn = $eventTurn; text = Protect-StudyText (Get-StudyTextParts $p.content) }
                    }
                }
                'event_msg/user_message' {
                    if ($p.message -is [string] -and $p.message) {
                        $fallback.Add(@{ key = 'prompt-' + (Get-StudyKey "$sessionId|$lineNo"); when = $when; turn = $eventTurn; text = $p.message })
                    }
                }
                'event_msg/task_complete' {
                    $records["close-$eventTurn"] = @{ kind = 'close'; when = $when; turn = $eventTurn; text = Protect-StudyText ([string]$p.last_agent_message) }
                }
                { $_ -in @('response_item/function_call','response_item/custom_tool_call','response_item/local_shell_call','response_item/web_search_call') } {
                    $name = if ($p.name) { [string]$p.name } else { [string]$p.type }
                    if ($name -notmatch '^[a-z0-9_.:-]{1,120}$') { $name = '확인 불가' }
                    $identity = if ($p.call_id) { $p.call_id } elseif ($p.id) { $p.id } else { "$sessionId|$lineNo" }
                    $key = 'tool-' + (Get-StudyKey ([string]$identity))
                    $records[$key] = @{ kind = 'tool'; when = $when; turn = $eventTurn; text = Protect-StudyText $name }
                    $activeWrapper = $null
                    if ($p.call_id -and $name -in 'exec','functions.exec') {
                        $code = [string]$p.input
                        $names = @([regex]::Matches($code, '\btools\.(exec_command|write_stdin|apply_patch)\s*\(') | ForEach-Object { $_.Groups[1].Value })
                        $batch = $code -match '(?s)^\s*const (\w+)\s*=\s*await Promise\.allSettled\(\[\s*tools\.(?:exec_command|write_stdin)\(\{.+\}\)\s*\]\);\s*for\s*\(\s*const (\w+) of \1\s*\)\s*text\(\2\);?\s*$'
                        $activeWrapper = @{ key=$key; when=$when; turn=$eventTurn; names=$names; shell=@{}; fileChanges=@{}; patchResult=$false; orderedBatch=$batch }
                        $wrappers[$p.call_id] = $activeWrapper
                    } elseif ($p.call_id -and $name -in 'wait','functions.wait') {
                        try { $waits[$p.call_id] = (Read-StudyJson ([string]$p.arguments)).cell_id } catch { }
                    }
                    if ($name -eq 'apply_patch' -or ($name -in 'exec','functions.exec' -and $p.input -match 'tools\.apply_patch\(')) {
                        $filePattern = '(?m)(?:^|\n|\\n)\*{3} (?:Add File|Update File|Delete File|Move to): ([^\r\n"''\\]+)'
                        foreach ($match in [regex]::Matches([string]$p.input, $filePattern)) {
                            $relative = $match.Groups[1].Value.Trim()
                            if ($relative -notmatch '(^[./]|[:<>]|(?:^|/)\.\.(?:/|$))' -and $relative.Length -lt 241) {
                                $records[($key + '-patch-' + (Get-StudyKey $relative))] = @{ kind = 'patch'; when = $when; turn = $eventTurn; path = Protect-StudyText $relative }
                            }
                        }
                    }
                }
                { $_ -in @('response_item/function_call_output','response_item/custom_tool_call_output') } {
                    $parent = $null
                    if ($p.call_id) {
                        $parent = $wrappers[$p.call_id]
                        if (-not $parent -and $waits[$p.call_id]) { $parent = $cells[$waits[$p.call_id]] }
                    }
                    if ($parent -and $parent.turn -eq $eventTurn) {
                        foreach ($part in @($p.output)) {
                            $body = if ($part -is [string]) { $part } else { $part.text }
                            if (-not $body) { continue }
                            if ($body -match '^Script running with cell ID ([a-z0-9:-]+)\b') { $cells[$Matches[1]] = $parent }
                            if ($body -eq '{}') { $parent.patchResult = $true; continue }
                            if (-not $body.StartsWith('{')) { continue }
                            try { $result = Read-StudyJson $body } catch { continue }
                            if ($result.status -eq 'fulfilled') { $result = $result.value }
                            if ($result -is [Collections.IDictionary] -and $result.chunk_id -is [string] -and
                                $result.wall_time_seconds -is [ValueType] -and $result.output -is [string] -and
                                ($result.ContainsKey('exit_code') -or $result.ContainsKey('session_id'))) {
                                $parent.shell[$result.chunk_id] = $true
                            }
                        }
                    }
                    $activeWrapper = $null
                    $outText = Get-StudyTextParts $p.output
                    $failed = $p.is_error -eq $true -or $p.output -match '^Error:' -or
                        $outText -match '(?im)^(?:error:|tool call failed|(?:Process exited with code|Exit code:)\s*[1-9]\d*\b)'
                    if ($failed) {
                        $id = if ($p.call_id) { $p.call_id } else { "$sessionId|$lineNo" }
                        $records['toolerror-' + (Get-StudyKey ([string]$id))] = @{ kind = 'error'; when = $when; turn = $eventTurn; label = '도구 결과에 오류 상태 또는 명시적 오류 표시' }
                    }
                }
                'event_msg/item_completed' {
                    if ($p.item.type -eq 'CommandExecution') {
                        $id = if ($p.item.id) { $p.item.id } else { "$sessionId|$lineNo" }
                        Add-StudyCommand $records ('command-' + (Get-StudyKey ([string]$id))) $when $eventTurn $p.item
                    } elseif ($activeWrapper -and $activeWrapper.turn -eq $eventTurn -and $p.item.type -eq 'FileChange' -and $p.item.id) {
                        $activeWrapper.fileChanges[$p.item.id] = $true
                    }
                }
                { $_ -in @('event_msg/error','event_msg/stream_error','event_msg/turn_aborted','event_msg/task_aborted') } {
                    $records['eventerror-' + (Get-StudyKey "$sessionId|$lineNo")] = @{ kind = 'error'; when = $when; turn = $eventTurn; label = "Codex 이벤트 $($p.type)" }
                }
                'token_usage_record/' {
                    $usage = Get-StudyUsageFields $p.usage
                    if ($p.response_id -and $usage.Count) {
                        $key = 'usage-' + (Get-StudyKey ([string]$p.response_id))
                        $records[$key] = @{ kind = 'usage'; when = $when; turn = $eventTurn; values = $usage }
                    }
                    if ($p.model -and ($turnModels[$eventTurn].model -ne $p.model)) {
                        Add-StudyModel $records $when $eventTurn $p.model $null
                    }
                    $totals = Get-StudyUsageFields $p.thread_token_usage
                    if ($totals.Count) {
                        $records["counter-$lineNo"] = @{ kind = 'counter'; when = $when; seq = $lineNo; values = $totals }
                    }
                }
                'event_msg/token_count' {
                    $totals = Get-StudyUsageFields $p.info.total_token_usage
                    if ($totals.Count) {
                        $records["counter-$lineNo"] = @{ kind = 'counter'; when = $when; seq = $lineNo; values = $totals }
                    }
                }
            }
        }

        foreach ($parent in $wrappers.Values) { Add-StudyInnerTools $records $parent }

        foreach ($msg in $fallback) {
            if (-not $responsePromptTurns[$msg.turn]) {
                Add-StudyPrompt $records $msg.key $msg.when $msg.turn $msg.text
            }
        }
        return @{ id = Get-StudyKey $sessionId; start = Get-StudyTime $meta.timestamp; records = $records; incomplete = $incomplete }
    } finally { $reader.Dispose() }
}
