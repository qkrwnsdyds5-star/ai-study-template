# AI 스터디 발표 및 공유 준비

## 독립 프로젝트 설치

기존 시스템이 등록된 Windows PC에서 원하는 프로젝트 폴더를 Codex의 루트로 열고 다음처럼 요청하세요.

| 요청 | 동작 |
| --- | --- |
| 기존 AI 스터디 자동화 시스템 적용해 줘. | 설치할 파일을 먼저 확인하고 현재 루트에 한 번 설치 |
| AI 스터디 자동화 시스템 설치 상태 확인해 줘. | 설치 버전·원본 버전·충돌 여부 확인. 쓰기 없음 |
| AI 스터디 자동화 시스템 업데이트해 줘. | 설치본과 원본을 대조하고 변경된 관리 파일만 갱신 |

이미 설치된 폴더라면 새로 적용해도 중복되지 않습니다. 변경한 관리 파일이 발견되면 원래 내용을 그대로 두고 중단합니다. AGENTS.md와 .gitignore의 관리 표시 바깥은 자유롭게 편집할 수 있습니다. 기존 프로젝트의 study 폴더에 다른 자료가 있으면 충돌로 처리합니다. 대상 폴더 루트에서 실행하세요. 현재 PC의 등록 경로는 `$HOME/.agents/skills/ai-study-setup`입니다. 원본이 이동하면 임의 검색하지 않습니다. 등록된 원본 위치 확인을 요청하세요.

설치 시 `study/INSTALL.local.json`에 버전·루트 경로 해시·새 식별자·관리 파일 해시를 저장합니다. 첫 보고서 요청 때 현재 경로의 로그만 모아 누적 상태를 만듭니다. 설치 전이라도 같은 경로에서 개발한 기록은 포함될 수 있습니다. 원본의 study, results, .git, 상태나 페이지 매핑을 가져오지 마세요. 다른 경로로 폴더를 이동하면 연결을 재검토하기 전까지 수집이 차단됩니다. 하위 Git 저장소와 하위 독립 설치본은 별도 프로젝트입니다. 표시가 없는 일반 하위 폴더는 같은 프로젝트로 봅니다.

1. 개발 후 **“AI 스터디 보고서 정리해 줘.”**로 시작하세요.
2. **“Notion 포트폴리오 만들어 줘.”**는 기존 비공개 AI STUDY ARCHIVE의 해당 프로젝트만 대상으로 합니다. 독립 설치의 임의 식별자를 해당 페이지 본문과 대조합니다. `study/NOTION.local.json`의 pending은 생성 여부 재확인, linked는 같은 페이지 검증 후 갱신을 뜻합니다. 식별자가 다르거나 동명 행이 모호하면 자동으로 수정하지 않습니다.
3. **“AI 스터디 발표 자료 만들어 줘.”**는 HTML을 생성합니다. 타이머와 예시 경로는 사용법 설명이며 설치에 포함된 자료가 아닙니다.

아래 Git 명령은 Git 저장소에만 적용합니다. 일반 폴더에서는 설치기가 Git을 초기화하지 않습니다. 나중에 저장소로 전환하면 첫 커밋 전에 제외 규칙과 추적 목록을 확인하세요. 독립 설치는 study, results/portfolio-assets, results/presentations와 자격증명 후보를 제외하며 다른 결과물 소스의 공개 여부는 해당 프로젝트에서 정합니다.

`study/`에서 상세 기록과 발표 근거를 확인합니다. 공유용 초안은 요청이 있을 때만 `study/share/`에 Markdown으로 선별합니다. GitHub에 넣을 공유본은 사용자가 검토한 뒤 `docs/study/`에 두세요. [포트폴리오 및 발표 근거 틀](PORTFOLIO.template.md)을 사용할 수 있습니다.

## 안전한 실행과 Skill 확인

개발 예시로 “이 폴더에 키보드와 터치로 하는 퍼즐 게임을 만들고, 임시 프로필에서 게임 화면만 검증해 줘.”라고 요청할 수 있습니다. 대상 URL·페이지·창을 먼저 정하고 AGENTS.md의 브라우저 규칙을 지키세요. 외부 연결이 필요 없는 HTML은 열기 전 통신을 막고, 검증이 끝나면 이번에 만든 프로필만 정리합니다. 기존 로그인은 승인받은 최소 범위에서만 사용합니다. 안전한 환경이 없으면 수행하지 못한 항목을 기록합니다. 이 지침 자체에 브라우저 권한을 제한하는 기능은 없습니다.

목록에 Skill이 빠졌다면 설치한 루트에서 새 대화를 열고 “현재 목록에서 ai-study-presentation이 보이는지만 확인해 줘. 제작은 하지 마.”라고 요청하세요. 필요하면 Codex를 재시작하세요. 제작 요청이 명확할 때는 AGENTS.md에서 해당 SKILL.md를 직접 참조합니다. 목록 표시와 실제 제작 권한은 별개입니다.

## 작업별 토큰

REPORT.md, WORK_LOG.md, COSTS.md는 같은 시각의 같은 작업별 표를 사용합니다. COSTS.md에서 턴별 근거를 확인하세요. 기존 state.local.json 형식은 유지합니다. 아래 명령은 저장본과 현재 분류를 읽어 숫자와 수집 시각만 반환합니다. 수집·문서 갱신이나 외부 전송은 없습니다.

```powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Update-StudyLog.ps1 -TaskSummaryOnly
```

| 작업 | 요약 필드 | study/PRESENTATION.local.md의 제목 |
|---|---|---|
| 자동화 설치·유지보수 | setup | `## 설치·유지보수 턴` |
| 프로젝트 개발 | development | `## 발표 대상 턴` (기존 정의) |
| 보고서·작업 기록 | report | `## 보고서 턴` |
| Notion 포트폴리오 | notion | `## Notion 턴` |
| HTML 발표 제작 | presentation | `## HTML 발표 턴` |
| 기타·미분류 | other | `## 기타 턴` 또는 근거 부족 |

- 한 제목 아래에 WORK_LOG.md의 `세션/턴`(각 12자리 16진수)을 대괄호 없이 한 줄에 하나씩 적습니다. 기존 제목과 다른 주제의 기록을 보존합니다. 개발 지정이 우선입니다. 개발 외 여러 범위가 충돌하면 기타로 둡니다. 기존 `## 기록 시스템 턴`은 참고 소계이며 작업별 합계에 더하지 않습니다.
- 지정이 없는 경우 단일 사용자 메시지 전문이 설치·업데이트·상태 확인, 보고서, Notion, 발표의 등록된 표준 요청과 일치할 때만 해당 작업에 배정합니다. 임의의 개발 문구나 키워드로 추정하지 않습니다. 복합 요청과 그 외 작업은 명확한 근거가 없으면 기타에 둡니다. 한 턴의 토큰을 비율로 쪼개지 않습니다.
- 고유 응답의 total_tokens만 더합니다. 캐시 입력과 추론 출력은 이미 포함된 세부 지표입니다. 유효한 구형 세션 누계는 기타에 한 번만 반영합니다. 사용량 미상은 확인 불가이며 관측 합계에서 빠집니다. 누계 대사 이상과 누락 여부는 COSTS.md에서 확인합니다.
- `cutoff`는 수집 기준 시각과 시차, `total`은 전체 관측 토큰입니다. 발표 도중 수집했다면 그 시각까지의 **부분 집계**입니다. 이후 응답은 다음 요청 시 수집합니다. 청구 증빙이 없는 실제 비용은 확인 불가입니다.
- Notion의 PORTFOLIO.md와 해당 페이지에는 같은 여섯 행·전체·기준 시각을 옮깁니다. 새 HTML의 `usage` 장에는 검토한 위 명령의 결과를 고정합니다. PowerShell에서 `& .\scripts\Update-StudyLog.ps1 -TaskSummaryOnly | ConvertTo-Json`으로 원고용 객체를 확인할 수 있습니다. 미확인 값은 `null`로 둡니다. 예전 집계와 시점이 다르면 두 시점과 범위를 구분합니다.

## AI 활용 사례 기록

최초 요청과 AI 응답을 후속 사용자 메시지, 수정된 결과물, 검증 기록과 시간순으로 비교합니다. 사용자가 기대와 결과의 차이를 직접 알려 줬거나 검증으로 요구사항 누락이 드러난 경우 근거를 적습니다. 의도 오해, 요구 누락, 디자인이나 동작의 불일치, 반복 수정, 프롬프트 구체화, 모델·도구 전환, 불필요한 복잡성, 사용자 정정을 각각 실제 증거에 따라 설명합니다. 전환이나 프롬프트 수정의 효과는 이후 결과에서 확인된 범위만 적습니다.

`study/CASES.local.md`에는 `확인된 AI 활용 실패`, `후보`, `새 요구`, `사용자 주도 방향 변경`, `기술 오류` 중 근거에 맞는 분류와 이유를 적습니다. 후보 검색에서 발견한 단어만으로 판정하지 않습니다. 읽은 범위에 확정 사례가 없으면 `확인된 사례 없음`을 적습니다. 대표 사례는 아래 순서로 기록합니다.

1. 최초 작업 목적
2. 실제 최초 사용자 프롬프트 또는 상세 기록 내 위치
3. AI가 생성한 최초 결과
4. 사용자가 기대한 결과
5. 사용자가 발견하거나 검증으로 확인된 문제점
6. 실제 수정 요청 프롬프트와 반복 수정의 순서
7. 수정 및 해결 과정
8. 최종 개선 결과와 확인한 테스트
9. 수정 전후 비교와 보존된 근거
10. AI 활용 과정에서 배운 점
11. 해결 여부와 남은 확인 항목
12. 관련 세션·턴 및 결과물 근거

## GitHub 첫 커밋 전 확인

| 저장할 파일 후보 | 제외할 파일 |
|---|---|
| `.gitignore`, `README.md`, `AGENTS.md`, `.agents/skills/ai-study-report/SKILL.md`, `.agents/skills/ai-study-notion/SKILL.md`, `scripts/*.ps1` | `study/` 전체. 보고서·프롬프트·상태·추가 마스킹 목록·공유 초안·로컬 Notion 페이지 매핑 포함 |
| `docs/study/`의 안내·틀·승인한 요약, `results/README.md` | 원본 JSONL, `*.local.json`, `.env` 계열, 자격증명·키·인증서 및 승인 전 결과와 화면 |
| 공개가 결정된 결과물 소스. 타이머 후보는 `results/study-timer/index.html`, `style.css`, `timer.js` | 토큰의 출처가 되는 세션 식별자, 실제 계정 정보, 로컬 사용자 경로 등 공개본에 불필요한 정보 |

1. `git status --short`에서 `.gitignore`의 추적 여부를 확인하세요. 미추적이면 첫 커밋 파일 목록에 포함하세요. `git check-ignore -v -- study/REPORT.md study/state.local.json`으로 로컬 기록 제외 규칙을 확인하고, `git ls-files -ci --exclude-standard`에서 이미 추적 중인 제외 대상이 있는지도 확인하세요.
2. 원본 템플릿에서는 `results/`를 기본 제외합니다. 독립 설치에서는 위의 두 자료 폴더를 제외합니다. 추가로 공유할 소스가 결정되면 해당 경로의 규칙과 변경 목록을 확인하세요.
3. 공유 후보를 준비했다면 `powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Test-StudyPrivacy.ps1 -IncludeShare`를 실행하세요. 검사기는 `study/share/`와 `docs/study/` 바로 아래 Markdown의 후보 건수를 출력합니다. 전체 기록을 옮기지 말고 검토를 마친 요약만 저장하세요.
4. 실제 프롬프트 발췌, URL, 화면, 문맥상 개인 식별 정보와 첨부 파일은 직접 확인하세요. 이미지에는 계정명, 브라우저 주소 표시줄, 채팅 내용 같은 정보가 보일 수 있습니다. GitHub Desktop의 변경 목록을 검토한 뒤 사용자가 저장 여부를 결정합니다.

## Notion과 HTML 발표에서 재사용할 근거

7분 보고서의 8개 주제에 프로젝트 설명, 실제 프롬프트 발췌, 주요 코드 경로, 테스트 결과, 실행 링크를 연결합니다. 기존 스크린샷과 비교 자료가 있으면 우선 사용합니다. 비교가 필요한 주요 단계에서만 결과물 버전이나 화면을 저장하고, 이전 화면이나 게시 링크가 없으면 `확인 불가`로 적습니다. 자료 검토를 마친 후 Notion 페이지와 HTML 발표 자료에 활용하고, 완성된 링크나 파일은 사용자가 직접 Discord에 공유합니다.

## HTML 발표 제작

**“AI 스터디 발표 자료 만들어 줘”**라고 요청하면 [발표 Skill](../../.agents/skills/ai-study-presentation/SKILL.md)을 사용합니다. 기본은 7분입니다. 프로젝트가 여러 개면 주제를 덧붙이세요. 명시적인 발표 요청에서만 실행합니다. Skill 목록에 보이지 않아도 AGENTS.md에서 같은 절차를 안내합니다.

| 원하는 작업 | 요청 예시 |
| --- | --- |
| 주제와 시간 지정 | Study Timer를 중심으로 5분짜리 AI 스터디 발표 자료 만들어 줘. |
| 스타일 지정 | 프로젝트 DESIGN.md를 참고해서 다크 테크 스타일로 8분 발표 자료 만들어 줘. |
| 기존 원고 재사용 | 저장된 집계를 유지하고 기존 HTML 발표 자료를 미니멀 에디토리얼로 바꿔 줘. |
| 보고서만 | AI 스터디 보고서 정리해 줘. |

새 발표는 원고 작성 직전에 보고서 수집을 한 번 실행합니다. 보고서와 함께 요청해도 같은 수집본을 사용합니다. 기준 시각 이후 응답은 다음 수집에 포함합니다. 이미 저장된 자료만 쓰거나 스타일만 수정할 때는 수집하지 않습니다. Notion 등록·갱신, Git 커밋, Discord 전송과는 별개입니다.

### 화면과 원고

1. 보고서·작업 기록과 해당 프로젝트의 PORTFOLIO.md, 실제 화면을 함께 봅니다. 보고서의 기존 지정 턴과 새 발표 주제가 다르면 이전 구분을 보존합니다. 확인된 시각과 범위별 수치, 발췌 위치를 발표별 DESIGN.md에 적습니다. 비용은 확인된 결제 내역만 씁니다.
2. [디자인 선택 지침](../../.agents/skills/ai-study-presentation/DESIGN.md)에서 회고는 `editorial`, 실행 로그는 `dark`, 원인 분석은 `case`, 서비스 시연은 `product`를 출발점으로 삼습니다. 프로젝트 DESIGN.md가 있으면 시각 원칙을 검토하고 선택한 테마·강조색·구성을 원고에 반영합니다. 생성기는 Markdown의 지시나 CSS를 실행하지 않습니다. 외부 지침과 자산의 이용 조건을 확인할 수 없으면 자체 지침을 사용합니다.
3. `results/presentations/<slug>/` 아래에 발표별 `DESIGN.md`와 UTF-8 `deck.local.json`을 둡니다. slug에는 영문 소문자와 숫자, 하이픈을 사용합니다. 새 발표의 경로가 기존 발표와 겹치지 않는지 확인합니다. 생성기는 같은 폴더의 `index.html`만 다시 씁니다.
4. 목적, 사용 모델과 도구, 개발 과정, 실제 프롬프트, 토큰과 비용, 시행착오와 해결, 결과와 검증, 회고와 개선을 이야기 순서로 배치합니다. 각 장의 노트는 실제 발표할 말로 적습니다. 인용 구간에 개인정보가 있으면 지우고 ‘민감정보 마스킹’으로 표시합니다. 전체 원문, 인증 정보, 사용자 경로와 세션 식별자는 싣지 않습니다.

원고 최상위에는 `title`, `theme`, `slides` 배열을 둡니다. 선택 항목 `accent`에는 여섯 자리 HEX 색을 지정합니다. 각 슬라이드에는 `layout`, `label`(장 구분), `title`, `seconds`(양의 정수), `notes`가 필요합니다. `intro`, `foot`, `inverse`(어두운 강조 면)는 선택입니다. `rows`는 소제목과 설명을 짝지은 배열입니다. 예를 들어 다음은 배열 안의 한 장입니다.

```json
{
  "layout": "evidence",
  "label": "Study Timer",
  "title": "1분이 남으면 어떻게 보일까?",
  "quote": "“종료 1분 전 시각적 경고”",
  "rows": [["확인 방법", "61초로 시작해 60초로 바뀌는 순간을 확인했다."]],
  "image": "results/portfolio-assets/study-timer/one-minute-warning.png",
  "caption": "실제 실행 화면에서 확인한 1분 경고",
  "foot": "사용자 요청 발췌",
  "seconds": 35,
  "notes": "설정 시간과 현재 남은 시간을 비교하며 경고가 나타나는 순간을 설명합니다."
}
```

| layout | 배치와 추가 항목 |
| --- | --- |
| cover · closing | 표지 도식 또는 결론과 다음 행동을 담은 rows |
| steps · compare | 순서가 있는 단계 또는 병렬 비교. rows 2~3개와 선택 인용 quote |
| evidence | 실제 화면 image와 설명 caption 필수. 검토한 results/ 하위 PNG 상대 경로와 짧은 rows, 선택 인용 quote |
| metric | 핵심 수치 value 필수. 단위와 범위 caption, 비교 근거 rows |
| usage | 작업별 표. 필수 장 속성 외에 위 요약 객체를 usage에 넣습니다. intro·rows·foot은 자동 생성합니다. quote는 사용하지 않습니다. 합계가 다르면 생성을 중단합니다. |

### 생성과 검증

PowerShell에서 프로젝트 루트를 기준으로 실행합니다. 첫 발표의 예시 경로를 실제 slug로 바꾸세요. 전체 300~600초로 구성합니다. 아래 생성 명령은 기존 원고만 사용하며 세션을 수집하지 않습니다.

```powershell
git check-ignore -v --no-index -- study/REPORT.md study/state.local.json results/presentations/ai-study-system/DESIGN.md results/presentations/ai-study-system/deck.local.json results/presentations/ai-study-system/index.html
git ls-files -ci --exclude-standard
git ls-files -- study/ results/presentations/ results/portfolio-assets/
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Test-StudyPrivacy.ps1
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Build-StudyPresentation.ps1 -Slug ai-study-system
```

- 두 추적 목록에 로컬 자료가 없고 제외 규칙이 적용돼야 합니다. 개인 기록과 발표 폴더를 강제 추가하지 않습니다. 재사용할 때는 생성기와 `scripts/presentation/template.html`, 기존 기록 스크립트와 Skill 폴더를 함께 가져갑니다.
- 기록 검사기는 발표 폴더를 검사하지 않습니다. 생성기는 텍스트의 일부 민감 패턴을 거부하고 PNG 부가 메타데이터를 제외합니다. 최종 HTML과 원고, 숨은 노트, 인용, 이미지 픽셀과 메타데이터는 별도로 검토하세요. 발표자 노트도 파일을 받은 사람이 볼 수 있습니다.
- **index.html 하나**를 빈 폴더에 복사하고 네트워크를 끈 실제 브라우저에서 엽니다. 모든 장에서 이미지·잘림, 첫 장과 끝 장, 버튼과 키보드, 전체 화면 복귀, 진행률과 노트의 누적 시간을 확인합니다. 데스크톱과 가로 화면은 16:9이며 좁은 세로 화면은 읽기 좋게 재배치됩니다. 화면을 누르면 이미지를 확대할 수 있습니다.
- 방향키와 Space로 이동합니다. Shift+Space는 이전 장, Home과 End는 처음과 끝, N은 노트, F는 전체 화면입니다. 노트는 같은 화면에 열립니다. 브라우저에서 인쇄할 때 배경 그래픽을 켜고 머리글·바닥글을 꺼서 경로 노출을 막습니다. PDF의 페이지 수와 이미지, 노트·조작부가 제외됐는지 확인합니다.

## Notion 포트폴리오 등록과 갱신

Codex 채팅에 다음처럼 요청하세요. Notion 전송이나 편집은 명시적인 Notion 등록·갱신 요청에서만 진행합니다. 실행 절차는 [프로젝트 Notion Skill](../../.agents/skills/ai-study-notion/SKILL.md)에 있습니다.

| 작업 | 요청 예시 |
| --- | --- |
| 기존 페이지 갱신 | `Notion 포트폴리오 갱신해 줘. 대상은 <기존 Notion 페이지 링크>야.` |
| 새 프로젝트 등록 | `Notion 포트폴리오에 <프로젝트 이름>을 새로 등록해 줘. 결과물은 <프로젝트 경로>, 상위는 <AI STUDY ARCHIVE 링크>야.` |
| 로컬 자료만 준비 | `Notion 포트폴리오 자료만 준비해 줘. Notion 전송은 하지 마.` |
| 실패 후 재시도 | `Notion 포트폴리오 갱신을 이어서 해 줘. 대상은 <페이지 링크>야.` |

- **기존 프로젝트**는 페이지 URL의 ID를 확인해 같은 행을 갱신합니다. 이름이 겹치거나 여러 프로젝트가 같은 GitHub 저장소를 쓰는 경우 대상 페이지 링크나 저장소 내 고유 프로젝트 경로를 함께 지정하세요. 편집 전 기록과 기존 집계 범위는 포트폴리오에 보존합니다.
- **신규 프로젝트**는 기존 `AI STUDY ARCHIVE`의 프로젝트 데이터베이스에서 등록 여부를 확인한 뒤 등록합니다. 재시도할 때는 생성된 페이지가 있는지 먼저 찾아서 같은 페이지를 사용합니다. 프로젝트와 페이지 ID를 연결한 로컬 매핑은 필요할 때만 `study/NOTION.local.json`에 보관합니다.
- **결과물과 집계**는 저장된 `study/REPORT.md`와 `study/WORK_LOG.md` 등에서 근거를 골라 `results/portfolio-assets/<project-slug>/PORTFOLIO.md`와 실제 결과물 PNG로 준비합니다. 최신 수집본이 필요하다면 보고서 갱신도 함께 요청하세요. 대표 이미지는 본문의 첫 블록에 배치할 수 있으며, 기존 갤러리에서 카드 미리보기와 실제 표시를 확인합니다.
- **전송 전 점검**에서는 비공개 공유 범위와 웹 게시 여부를 확인합니다. 기록 검사와 별도로 전송할 본문·프롬프트·링크·PNG를 검토합니다. Git 제외 규칙의 적용과 이미 추적된 파일 여부도 확인합니다. 자료와 공유 범위를 확인할 수 없으면 전송을 보류합니다.
- **전송 승인과 재시도**가 필요한 경우는 기본 샌드박스가 해당 Notion 업로드 호스트에 연결하지 못할 때입니다. 지정된 PNG 한 장을 Notion에 직접 보내는 명령에만 일회성 승인을 요청합니다. 실패 후에는 페이지와 업로드 상태를 다시 확인한 뒤 누락된 작업만 재시도합니다. 만료가 확인된 업로드 URL은 새로 발급합니다. 완료된 파일과 기존 페이지는 재사용합니다.

로컬 제외 규칙은 프로젝트 루트에서 다음처럼 확인할 수 있습니다. 경로의 `project-slug`와 파일명은 실제 자료에 맞춰 바꾸세요. 확인 명령은 기록이나 인증 정보를 출력하지 않습니다.

```powershell
git check-ignore -v --no-index -- study/REPORT.md study/WORK_LOG.md study/NOTION.local.json results/portfolio-assets/project-slug/PORTFOLIO.md results/portfolio-assets/project-slug/screen.png
git ls-files -ci --exclude-standard
git ls-files -- study/ results/portfolio-assets/
```
