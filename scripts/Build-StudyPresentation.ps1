[CmdletBinding()]
param([Parameter(Mandatory)][ValidatePattern('^[a-z0-9][a-z0-9-]{0,63}$')][string]$Slug)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/StudyLog.Common.ps1"
. "$PSScriptRoot/StudyLog.Report.ps1"
$root = Split-Path -Parent $PSScriptRoot
$folder = Join-Path $root "results/presentations/$Slug"
$source = Join-Path $folder 'deck.local.json'
$output = Join-Path $folder 'index.html'
$mask = Join-Path $root 'study/MASK.local.txt'
foreach ($path in @($source,$output,$mask)) { Assert-LocalStudyPath $root $path }
if (Test-Path -LiteralPath "$root/.git") {
    foreach ($relative in @("results/presentations/$Slug/index.html","results/presentations/$Slug/deck.local.json")) {
        git -C $root check-ignore -q -- $relative
        if ($LASTEXITCODE -ne 0) { throw 'Check Git tracking and ignore rules before building.' }
    }
}
$script:literalMasks = @()
if (Test-Path -LiteralPath $mask) {
    $script:literalMasks = @([IO.File]::ReadAllLines($mask) | Where-Object { $_.Length -ge 2 })
}

function Read-SlideText($value) {
    if ($value -isnot [string] -or -not $value.Trim()) { throw 'Missing slide text.' }
    if ((Protect-StudyText $value) -cne $value -or
        $value -match '(?i)[a-z]:[\\/]|(?:https?|file)://|\\\\|/(?:home|users)/|[0-9a-f]{12}/[0-9a-f]{12}|\b[0-9a-f]{32}\b|[\w.-]+@[\w.-]+\.\w+') {
        throw 'deck.local.json: review private data before export.'
    }
    return $value.Trim()
}

function Read-SlidePng([string]$relative) {
    if ($relative -notmatch '^results/(?:[a-z0-9_-]+/)+[a-z0-9_.-]+\.png$') { throw 'Expected a project PNG in results/.' }
    $path = Join-Path $root $relative
    Assert-LocalStudyPath $root $path
    $bytes = [IO.File]::ReadAllBytes($path)
    if ($bytes.Length -lt 45 -or [BitConverter]::ToString($bytes,0,8) -ne '89-50-4E-47-0D-0A-1A-0A') { throw 'Invalid PNG.' }
    # Retain only pixel data, palette and transparency, never text/EXIF or trailing data.
    $clean = [IO.MemoryStream]::new()
    try {
        $clean.Write($bytes,0,8)
        $pos = 8
        while ($pos + 12 -le $bytes.Length) {
            $size = [Net.IPAddress]::NetworkToHostOrder([BitConverter]::ToInt32($bytes,$pos))
            if ($size -lt 0 -or $size -gt $bytes.Length - $pos - 12) { break }
            $type = [Text.Encoding]::ASCII.GetString($bytes,$pos+4,4)
            if ($type -cin @('IHDR','PLTE','tRNS','IDAT','IEND')) { $clean.Write($bytes,$pos,$size+12) }
            if ($type -ceq 'IEND') { return 'data:image/png;base64,' + [Convert]::ToBase64String($clean.ToArray()) }
            $pos += $size+12
        }
        throw 'Incomplete PNG.'
    } finally { $clean.Dispose() }
}

$draft = ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($source))
if ($draft.theme -cnotin @('case','editorial','dark','product')) { throw 'Unknown theme.' }
$deck = [ordered]@{ title=Read-SlideText $draft.title; theme=$draft.theme; slides=@() }
if ($draft.accent) {
    if ($draft.accent -notmatch '^#[0-9a-f]{6}$') { throw 'Expected #RRGGBB.' }
    $deck.accent = $draft.accent
}
$total = 0
foreach ($item in $draft.slides) {
    if ($item.layout -cnotin @('cover','steps','compare','evidence','gallery','metric','breakdown','usage','closing')) { throw 'Unknown slide layout.' }
    if ($item.seconds -isnot [int] -and $item.seconds -isnot [long]) { throw 'Expected whole seconds.' }
    if ($item.seconds -lt 1 -or $item.seconds -gt 600) { throw 'Invalid slide duration.' }
    $total += $item.seconds
    $slide = [ordered]@{layout=$item.layout; seconds=$item.seconds; rows=@()}
    foreach ($key in @('label','title','notes')) { $slide[$key] = Read-SlideText $item.$key }
    foreach ($key in @('intro','foot','value','caption','quote')) {
        if ($item.$key) { $slide[$key] = Read-SlideText $item.$key }
    }
    foreach ($row in $item.rows) {
        if ($row -isnot [array] -or $row.Count -ne 2) { throw 'Expected a pair per row.' }
        $slide.rows += ,@((Read-SlideText $row[0]), (Read-SlideText $row[1]))
    }
    if ($item.layout -eq 'usage') {
        # Freeze the reviewed summary in the draft. Never reopen a live archive on rebuild.
        $usage = $item.usage
        if ($slide.rows.Count -or $slide.intro -or $slide.quote -or $slide.foot) { throw 'Usage slide generates its own rows, intro and foot.' }
        $at = Read-SlideText $usage.cutoff
        if ($at -ne '확인 불가') {
            [void][DateTimeOffset]::ParseExact($at,'yyyy-MM-dd HH:mm:ss zzz',[Globalization.CultureInfo]::InvariantCulture)
        }
        $sum = 0L
        $known = $false
        foreach ($field in @('total') + @($script:taskLabels.Keys)) {
            if ($field -notin $usage.PSObject.Properties.Name) { throw 'Missing usage field.' }
            $v = $usage.$field
            if ($null -eq $v) { continue }
            if (($v -isnot [long] -and $v -isnot [int]) -or $v -lt 0 -or $v -gt 9007199254740991) { throw 'Invalid token count.' }
            if ($field -ne 'total') { $sum += $v; $known = $true }
        }
        if ($known -ne ($null -ne $usage.total) -or ($known -and $sum -ne $usage.total)) { throw 'Usage sum mismatch.' }
        $amount = if ($known) { '{0:N0}' -f $sum } else { '확인 불가' }
        $slide.intro = Read-SlideText "전체 관측 $amount 토큰 · 수집 기준 $at"
        foreach ($pair in (Format-StudyTaskRows $usage)) {
            $slide.rows += ,@((Read-SlideText $pair[0]), (Read-SlideText $pair[1]))
        }
        $slide.foot = '발표 중 수집한 값은 일부 구간만 포함합니다. 증빙 없는 실제 비용은 확인 불가입니다.'
    }
    if ($item.layout -eq 'evidence') {
        $slide.image = Read-SlidePng $item.image
        $slide.caption = Read-SlideText $item.caption
    }
    if ($item.layout -eq 'gallery') {
        if ($item.images.Count -notin @(2,3)) { throw 'Expected two or three screenshots.' }
        $slide.images = @(foreach ($picture in $item.images) {
            [ordered]@{
                image = Read-SlidePng $picture.image
                caption = Read-SlideText $picture.caption
                portrait = ($picture.portrait -is [bool] -and $picture.portrait)
            }
        })
    }
    if ($item.layout -eq 'breakdown') {
        # Keep exact counts, including small categories. Round only the displayed percentages.
        if ($item.parts.Count -notin @(2,3,4)) { throw 'Expected two to four categories.' }
        $sum = 0L
        $slide.parts = @(foreach ($part in $item.parts) {
            if (($part.count -isnot [int] -and $part.count -isnot [long]) -or
                $part.count -lt 0 -or $part.count -gt 9007199254740991) { throw 'Invalid count.' }
            $sum += $part.count
            [ordered]@{ label=Read-SlideText $part.label; count=$part.count }
        })
        if ($sum -le 0 -or $sum -gt 9007199254740991 -or $sum -ne $item.total) { throw 'Category sum must equal total.' }
        $slide.total = $sum
        $slide.caption = Read-SlideText $item.caption
    }
    if ($item.layout -eq 'metric' -and !$slide.value) { throw 'Missing metric.' }
    if ($item.inverse -eq $true) { $slide.inverse = $true }
    $deck.slides += $slide
}
if ($total -lt 300 -or $total -gt 600) { throw 'Expected a 5 to 10 minute presentation.' }
$template = [IO.File]::ReadAllText("$PSScriptRoot/presentation/template.html")
# Only reviewed fields enter the file. Escape the script boundary even inside JSON strings.
$json = (ConvertTo-Json -InputObject $deck -Depth 8 -Compress).Replace('<','\u003c').Replace('>','\u003e').Replace('&','\u0026')
$html = $template.Replace('@@DECK@@',$json)
[IO.File]::WriteAllText($output,$html,[Text.UTF8Encoding]::new($false))
[pscustomobject]@{ File="results/presentations/$Slug/index.html"; Slides=$deck.slides.Count; Seconds=$total; Bytes=(Get-Item -LiteralPath $output).Length }
