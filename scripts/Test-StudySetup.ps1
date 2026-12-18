[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$original=Split-Path -Parent $PSScriptRoot
. "$original/setup/ai-study-setup/Paths.ps1"
$base=Join-Path ([IO.Path]::GetTempPath()) ('ai-study-test-'+[Guid]::NewGuid().ToString('N'))
Assert-SetupPath $base -Directory
if ($base.StartsWith($original+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Tests require a temporary directory outside the source.' }
$helper="$base\helper"
$engine="$helper\Invoke-StudySetup.ps1"
$first="$base\독립 프로젝트"
$second="$base\독립 프로젝트-2"
$other="$base\other"
$marker='study\INSTALL.local.json'
function Assert-SetupTest($Condition,[string]$Label) {
    if (!$Condition) { throw "FAIL $Label" }
    Write-Output "PASS $Label"
}
function Test-Blocked([scriptblock]$Operation,[string]$Pattern) {
    try { $null=& $Operation }
    catch {
        if ($_.Exception.Message -notmatch $Pattern) { throw }
        return $true
    }
    $false
}
function Set-FixtureText($Path,$Text) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path,$Text,$StudyUtf8)
}
function Invoke-FixtureSetup($Root,[string]$Mode='Install',[switch]$Apply) {
    Push-Location -LiteralPath $Root
    try { & $engine -Action $Mode -Apply:$Apply -ExpectedRoot $Root }
    finally { Pop-Location }
}
function New-TestTranscript($Path,$Working,$TokenCount,$Key,$TurnRoot=$Working) {
    $at='2025-02-01T12:00:00Z'
    $rows=@(
        @{type='session_meta';payload=@{id=$Key;cwd=$Working}},
        @{type='turn_context';payload=@{turn_id=$Key;model='fixture';cwd=$TurnRoot}},
        @{type='event_msg';payload=@{type='user_message';message="prompt-$Key"}},
        @{type='token_usage_record';payload=@{response_id=$Key;usage=@{total_tokens=$TokenCount;input_tokens=$TokenCount;output_tokens=0}}}
    )
    $lines=foreach ($row in $rows) { $row.timestamp=$at;ConvertTo-Json -InputObject $row -Depth 6 -Compress }
    Set-FixtureText $Path ($lines -join [Environment]::NewLine)
}
function Set-TestSource($Location) {
    Set-FixtureText "$helper\source.local.json" (ConvertTo-Json -InputObject @{source=$Location})
}
function Get-FixtureScope($Root) {
    $fixtures="$Root\inputs"
    New-TestTranscript "$fixtures\a.jsonl" $first 37 'alpha'
    New-TestTranscript "$fixtures\b.jsonl" $second 61 'bravo'
    New-TestTranscript "$fixtures\other.jsonl" $original 9000 'template'
    New-TestTranscript "$fixtures\mix.jsonl" $first 5000 'mixed' $second
    New-TestTranscript "$fixtures\child.jsonl" "$first\child" 71 'child'
    & "$Root\scripts\Update-StudyLog.ps1" -SessionsPath $fixtures
}

$junction="$other\scripts"
$symbolic="$other\AGENTS.md"
try {
    foreach ($dir in @($helper,$first,$second,$other)) { [void][IO.Directory]::CreateDirectory($dir) }
    Copy-Item -LiteralPath "$original/setup/ai-study-setup/Paths.ps1","$original/setup/ai-study-setup/Invoke-StudySetup.ps1" -Destination $helper
    Set-TestSource "$base\missing"
    Assert-SetupTest (Test-Blocked {Invoke-FixtureSetup $first -Apply} 'missing') 'no fallback source search'
    Set-TestSource $original
    Assert-SetupTest (Test-Blocked {Invoke-FixtureSetup $original -Apply} 'independent') 'source cannot be a target'
    Push-Location -LiteralPath $first
    try {
        Assert-SetupTest (Test-Blocked {& $engine -Action Install -ExpectedRoot $other -Apply} 'ExpectedRoot') 'cwd mismatch'
    } finally { Pop-Location }
    Assert-SetupTest (Test-Blocked {Assert-SetupPath "$first\..\other\out"} 'traversal') 'parent traversal'
    $preview=@(Invoke-FixtureSetup $first)
    Assert-SetupTest (@($preview -match '^CREATE ').Count -eq 18 -and [IO.Directory]::GetFileSystemEntries($first).Length -eq 0) 'read-only preview'
    $null=Invoke-FixtureSetup $first -Apply
    $all=@(Get-ChildItem -LiteralPath $first -File -Force -Recurse | ForEach-Object { $_.FullName.Substring($first.Length+1).Replace('\','/') })
    $expected=@($StudyPayload)+@('AGENTS.md','.gitignore','study/INSTALL.local.json')
    Assert-SetupTest (!(Compare-Object $expected $all) -and !(Test-Path "$first\.git")) 'exact payload, no credentials, prior state, results or Git'
    $check=[IO.File]::ReadAllText("$first\$marker")
    $status=Invoke-FixtureSetup $first -Apply
    Assert-SetupTest (($status -match 'Up to date') -and $check -ceq [IO.File]::ReadAllText("$first\$marker")) 'repeat installation'
    $null=Invoke-FixtureSetup $first Status
    $content='existing Korean text / 사용자 규칙'
    Set-FixtureText "$second\AGENTS.md" $content
    Set-FixtureText "$second\.gitignore" 'custom/'
    Set-FixtureText "$second\app.js" 'const original = true'
    $null=Invoke-FixtureSetup $second -Apply
    Assert-SetupTest ([IO.File]::ReadAllText("$second\AGENTS.md").StartsWith($content) -and [IO.File]::ReadAllText("$second\.gitignore").StartsWith('custom/') -and [IO.File]::ReadAllText("$second\app.js") -eq 'const original = true') 'existing files and rule blocks preserved'
    $conflict="$other\scripts\Update-StudyLog.ps1"
    Set-FixtureText $conflict 'user script'
    Assert-SetupTest ((Test-Blocked {Invoke-FixtureSetup $other -Apply} 'not managed') -and !(Test-Path "$other\AGENTS.md") -and [IO.File]::ReadAllText($conflict) -eq 'user script') 'preflight file conflict'
    [IO.File]::Delete($conflict)
    [IO.Directory]::Delete($junction)
    [void][IO.Directory]::CreateDirectory("$base\outside")
    try { $null=New-Item -ItemType Junction -Path $junction -Target "$base\outside" -ErrorAction Stop }
    catch { if (!(Test-Path -LiteralPath $junction)) { Write-Output 'SKIP junction creation unavailable' } }
    if (Test-Path -LiteralPath $junction) {
        Assert-SetupTest ((Test-Blocked {Invoke-FixtureSetup $other -Apply} 'reparse') -and ![IO.Directory]::GetFileSystemEntries("$base\outside").Length) 'junction escape'
        [IO.Directory]::Delete($junction)
    }
    $sentinel="$base\outside\safe.txt"
    Set-FixtureText $sentinel 'unchanged'
    try { $null=New-Item -ItemType SymbolicLink -Path $symbolic -Target $sentinel -ErrorAction Stop }
    catch { if (!(Test-Path -LiteralPath $symbolic)) { Write-Output 'SKIP symbolic link creation unavailable' } }
    if (Test-Path -LiteralPath $symbolic) {
        Assert-SetupTest ((Test-Blocked {Invoke-FixtureSetup $other -Apply} 'reparse') -and [IO.File]::ReadAllText($sentinel) -ceq 'unchanged') 'symbolic file link escape'
        [IO.File]::Delete($symbolic)
    }
    Set-FixtureText "$other\AGENTS.md" $content
    Set-FixtureText "$other\.gitignore" 'locked'
    $handle=[IO.File]::Open("$other\.gitignore",'Open','Read','Read')
    try { $rollback=Test-Blocked {Invoke-FixtureSetup $other -Apply} 'Rolled back' } finally { $handle.Dispose() }
    Assert-SetupTest ($rollback -and [IO.File]::ReadAllText("$other\AGENTS.md") -ceq $content -and [IO.Directory]::GetFileSystemEntries($other).Length -eq 2) 'write failure after first replacement restored both files'
    $stage="$base\release"
    foreach ($name in (@($StudyPayload)+@($StudyBlocks.Values))) {
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName("$stage\$name"))
        [IO.File]::Copy("$original\$name","$stage\$name")
    }
    Set-FixtureText "$stage\study\state.local.json" 'synthetic-history'
    Set-FixtureText "$stage\.env" 'fixture'
    Set-FixtureText "$stage\scripts\unexpected.ps1" 'not in release'
    Set-FixtureText "$stage\docs\study\README.md" 'updated fixture'
    $release=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText("$original\setup\release.json"))
    $oldVersion=[version]$release.version
    $release.version="$($oldVersion.Major).$($oldVersion.Minor).$($oldVersion.Build+1)"
    $release.files.'docs/study/README.md'=Get-SetupHash $StudyUtf8.GetBytes('updated fixture')
    Set-FixtureText "$stage\setup\release.json" (ConvertTo-Json -InputObject $release -Depth 5)
    Set-TestSource $stage
    Set-FixtureText "$second\study\NOTES.md" 'private notes'
    [IO.File]::AppendAllText("$second\AGENTS.md","추가한 사용자 규칙")
    [IO.File]::AppendAllText("$second\.gitignore","more-custom/")
    $beforeUpdate=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText("$second\$marker"))
    Assert-SetupTest (Test-Blocked {Invoke-FixtureSetup $second Install -Apply} 'Explicit Update') 'install cannot silently update'
    $null=Invoke-FixtureSetup $second Update -Apply
    $afterUpdate=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText("$second\$marker"))
    Assert-SetupTest ([IO.File]::ReadAllText("$second\AGENTS.md").EndsWith('추가한 사용자 규칙') -and [IO.File]::ReadAllText("$second\.gitignore").EndsWith('more-custom/')) 'later user changes outside managed regions preserved'
    Assert-SetupTest ($afterUpdate.version -eq $release.version -and $afterUpdate.projectId -eq $beforeUpdate.projectId -and [IO.File]::ReadAllText("$second\docs\study\README.md") -eq 'updated fixture' -and [IO.File]::ReadAllText("$second\study\NOTES.md") -eq 'private notes' -and !(Test-Path "$second\.env") -and !(Test-Path "$second\study\state.local.json") -and !(Test-Path "$second\scripts\unexpected.ps1")) 'update preserves identity, notes and allowlist'
    Assert-SetupTest ((Invoke-FixtureSetup $second Update -Apply) -match 'Up to date') 'repeat update'
    Set-FixtureText "$stage\docs\study\README.md" 'unreleased'
    Assert-SetupTest (Test-Blocked {Invoke-FixtureSetup $second Update -Apply} 'Unreleased') 'changed source blocked'
    Set-TestSource $original
    [void][IO.Directory]::CreateDirectory("$first\child")
    $null=Invoke-FixtureSetup "$first\child" -Apply
    $a=Get-FixtureScope $first
    $b=Get-FixtureScope $second
    $c=Get-FixtureScope "$first\child"
    Assert-SetupTest ($a.TotalTokens -eq 37 -and $b.TotalTokens -eq 61 -and $c.TotalTokens -eq 71 -and $a.ArchivedSessions -eq 1 -and $b.ArchivedSessions -eq 1 -and $c.ArchivedSessions -eq 1) 'separate project, sibling, child and mixed sessions'
    Assert-SetupTest ([IO.File]::ReadAllText("$first\study\PROMPTS.md") -notmatch 'prompt-(bravo|mixed|template|child)' -and [IO.File]::ReadAllText("$first\study\REPORT.md") -match '37') 'isolated prompt and report'
    $rerender=& "$first\scripts\Update-StudyLog.ps1" -RenderOnly
    $privacy=@(& "$first\scripts\Test-StudyPrivacy.ps1" | Where-Object CandidateFields)
    Assert-SetupTest ($rerender.TotalTokens -eq 37 -and !$privacy.Count) 'render-only and privacy'
    $notion="$first\scripts\StudyNotionLink.ps1"
    $id=(& $notion).projectId
    $ids=@{ArchiveId=('a'*32);DataSourceId=('b'*32)}
    & $notion -Action Reserve @ids
    Assert-SetupTest (Test-Blocked {& $notion -Action Reserve @ids} 'Already reserved') 'pending registration blocks duplicate'
    Assert-SetupTest (Test-Blocked {& $notion -Action Confirm @ids -PageId ('c'*32) -VerifiedProjectId $afterUpdate.projectId} 'Verify') 'foreign project marker blocked'
    & $notion -Action Confirm @ids -PageId ('c'*32) -VerifiedProjectId $id
    Assert-SetupTest ((& $notion).state -eq 'linked' -and (Test-Blocked {& $notion -Action Confirm @ids -PageId ('d'*32) -VerifiedProjectId $id} 'reassignment')) 'local mapping cannot switch pages'
    [IO.File]::Copy("$first\study\NOTION.local.json","$second\study\NOTION.local.json")
    Assert-SetupTest (Test-Blocked {& "$second\scripts\StudyNotionLink.ps1"} 'does not belong') 'foreign Notion file blocked'
    [IO.File]::Copy("$first\study\state.local.json","$second\study\state.local.json",$true)
    Assert-SetupTest (Test-Blocked {& "$second\scripts\Update-StudyLog.ps1" -RenderOnly} 'mismatch') 'foreign archive blocked'
    $deck=@{title='Demo';theme='case';slides=@(@{layout='cover';label='start';title='one';notes='note';seconds=180},@{layout='closing';label='end';title='two';notes='note';seconds=240;rows=@(@('left','right'),@('demo','result'))})}
    Set-FixtureText "$first\results\presentations\demo\deck.local.json" (ConvertTo-Json -InputObject $deck -Depth 6)
    $demo=& "$first\scripts\Build-StudyPresentation.ps1" -Slug demo
    Assert-SetupTest ($demo.Seconds -eq 420 -and [IO.File]::Exists("$first\results\presentations\demo\index.html")) 'offline presentation from independent draft'
    $draft="$first\results\presentations\demo\deck.local.json"
    $deck.slides[0].seconds=120
    $deck.slides+=@{layout='usage';title='Tokens';seconds=60;label='Tasks';notes='note';usage=(& "$first\scripts\Update-StudyLog.ps1" -TaskSummaryOnly)}
    Set-FixtureText $draft (ConvertTo-Json -InputObject $deck -Depth 6)
    $demo=& "$first\scripts\Build-StudyPresentation.ps1" -Slug demo
    $html=[IO.File]::ReadAllText("$first\results\presentations\demo\index.html")
    Assert-SetupTest ($demo.Seconds -eq 420 -and $html.Contains('기타·미분류') -and $html.Contains('기준 시각까지') -and $html.Contains($deck.slides[2].usage.cutoff) -and $html.Contains("default-src 'none'") -and !$html.Contains('prompt-alpha')) 'frozen task summary, cutoff, partial presentation and CSP'
    $deck.slides[2].usage.total=38
    Set-FixtureText $draft (ConvertTo-Json -InputObject $deck -Depth 6)
    Assert-SetupTest ((Test-Blocked {& "$first\scripts\Build-StudyPresentation.ps1" -Slug demo} 'Usage sum mismatch') -and $html -ceq [IO.File]::ReadAllText("$first\results\presentations\demo\index.html")) 'invalid task sum blocked before replacing HTML'
    if (Test-Path -LiteralPath "$original\.git") {
        Push-Location -LiteralPath $first
        try {
            $ignored=@(git --no-optional-locks --git-dir="$original\.git" --work-tree="$first" check-ignore --no-index -- study/REPORT.md study/INSTALL.local.json study/NOTION.local.json results/presentations/demo/index.html results/portfolio-assets/demo/a.png .env local.jsonl)
            Assert-SetupTest ($LASTEXITCODE -eq 0 -and $ignored.Count -eq 7) 'Git ignore without repository creation'
        } finally { Pop-Location }
    }
    $file="$first\docs\study\README.md"
    [IO.File]::AppendAllText($file,'user edit')
    Assert-SetupTest (Test-Blocked {Invoke-FixtureSetup $first Update -Apply} 'modified') 'user edit protected'
    $agentPath="$first\AGENTS.md"
    [IO.File]::WriteAllText($agentPath,([IO.File]::ReadAllText($agentPath).Replace('AI 스터디 요청 처리','custom')))
    Assert-SetupTest (Test-Blocked {Invoke-FixtureSetup $first Update -Apply} 'Edited managed') 'managed section edit protected'
} finally {
    if ([IO.File]::Exists($symbolic) -and ([IO.File]::GetAttributes($symbolic) -band [IO.FileAttributes]::ReparsePoint)) {
        [IO.File]::Delete($symbolic)
    }
    if ([IO.Directory]::Exists($junction) -and ([IO.File]::GetAttributes($junction) -band [IO.FileAttributes]::ReparsePoint)) {
        [IO.Directory]::Delete($junction)
    }
    $resolved=(Resolve-Path -LiteralPath $base).ProviderPath
    if ($resolved -eq $base -and [IO.Path]::GetDirectoryName($resolved) -eq [IO.Path]::GetTempPath().TrimEnd('\') -and
        [IO.Path]::GetFileName($resolved) -match '^ai-study-test-[0-9a-f]{32}$') {
        Assert-SetupPath $resolved -Directory -MustExist
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
