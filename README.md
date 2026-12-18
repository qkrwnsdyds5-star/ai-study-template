# 개인 AI 스터디 기록 시스템

Windows용 Codex에서 웹사이트나 게임을 평소처럼 개발한 뒤, 발표 전에 **“AI 스터디 보고서 정리해 줘”**라고 요청하세요. Codex가 이 프로젝트의 로컬 세션 기록을 모아 상세 기록과 7분 발표용 보고서를 만듭니다. 별도 설치, API 키, 훅 승인은 필요하지 않습니다.

## 1. 요청하고 결과 보기

1. ChatGPT 데스크톱 앱의 Codex에서 이 프로젝트 폴더를 엽니다.
2. 작업 후 “AI 스터디 보고서 정리해 줘”라고 입력합니다. “이번 프로젝트의 작업 기록을 정리해 줘”, “AI 스터디 발표 자료 만들어 줘”도 사용할 수 있습니다. 현재 발표 자료는 7분 Markdown 보고서와 근거 목록으로 준비합니다.
3. 응답이 가리키는 `study/REPORT.md`를 먼저 읽습니다. 작업 증거는 `study/WORK_LOG.md`에서 찾을 수 있습니다.

프로젝트 Skill은 `.agents/skills/ai-study-report/SKILL.md`입니다. 설치된 Codex의 로컬 스킬 목록에서 이 파일이 활성 상태로 검색되는 것을 확인했습니다. 열린 창에 반영되지 않으면 프로젝트를 다시 열거나 새 Codex 대화에서 요청하세요. 입력창에서 `$ai-study-report`를 선택할 수도 있습니다. `AGENTS.md`에도 같은 절차가 있어 Skill 선택이 안 될 때 자연어 요청으로 실행할 수 있습니다. [Codex Skill 문서](https://learn.chatgpt.com/docs/build-skills)

직접 생성할 때는 프로젝트 폴더의 PowerShell에서 다음 명령을 사용하세요. `-Preview`는 파일을 쓰지 않고 집계만 확인합니다. `-RenderOnly`는 이미 저장된 상태에서 보충 기록을 반영해 문서만 다시 작성합니다.

~~~powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Update-StudyLog.ps1
~~~

## 2. 어떤 파일이 만들어지나요?

| 파일 | 내용 |
|---|---|
| `study/REPORT.md` | 7분 발표 순서. 개요, 모델·도구, 개발 과정, 실제 프롬프트 발췌, 토큰·비용, 실패와 해결, 결과물, 배운 점 |
| `study/WORK_LOG.md` | 작업 기간, 시간순 실행 기록, Git 변경 파일과 최근 종료 메시지 |
| `study/PROMPTS.md`, `MODELS.md` | 마스킹한 실제 프롬프트, 모델·추론 수준, 상위 호출과 근거가 있는 내부 호출 |
| `study/FAILURES.md`, `COSTS.md` | 검토한 AI 활용 사례, 기술 오류, 검색 단서, 프로젝트·작업 범위별 토큰과 비용 |
| `study/state.local.json` | 여러 세션에 걸쳐 쌓이는 로컬 보관 기록 |
| `study/NOTES.md`, `PRESENTATION.local.md`, `CASES.local.md` | 수집기가 덮어쓰지 않는 보충 기록, 발표 범위와 결과물 근거, 대화 맥락에서 검토한 사례 |
| `results/` | 스크린샷, 영상, 빌드 등을 보관하는 폴더 |

`study/PRESENTATION.local.md`의 `## 발표 대상 턴`, `## 기록 시스템 턴`에는 `WORK_LOG.md`의 `세션/턴` 식별자를 대괄호 없이 한 줄에 하나씩 입력합니다. 지정한 턴을 기준으로 발표용 프롬프트와 모델·도구를 선별하고 응답별 토큰을 별도로 집계합니다. `## 발표 주제`, `## 발표 개발 목적`, `## 발표 대상 AI 활용`, `## AI 활용 사례 요약`, `## 발표 대상 기술 문제`, `## 발표 대상 결과물`, `## 결과물 테스트`, `## 발표 자료 근거`, `## 발표 대상에서 배운 점`에는 해당 작업의 근거를 정리합니다. 사례는 최초 요청과 후속 결과를 대조해 작성합니다. 세부 사례 형식은 [공유 및 발표 준비 안내](docs/study/README.md)에 있습니다.

비용 확인은 별도입니다. 실제 결제 내역에서 확인한 항목이 있는 경우에만 `## 확인된 Plus 구독료` 또는 `## 확인된 추가 비용` 아래에 날짜·금액·통화·근거를 적으세요. 영수증의 결제번호나 개인정보는 빼세요. 값이 없으면 확인 불가로 표시합니다. 토큰으로 청구액을 계산하지 않습니다.

## 3. 기록 범위와 보관

- 이 Windows 환경의 기본 `%USERPROFILE%\.codex\sessions`와 `archived_sessions`에 있는 로컬 JSONL만 기본 수집 대상으로 사용합니다. 프로젝트 경로와 턴의 작업 폴더를 확인합니다. 중첩 Git 저장소, 다른 프로젝트로 이동한 세션, 확인된 분기·서브에이전트 기록은 제외합니다.
- 네트워크 경로, 디렉터리 연결점, 심볼릭 링크를 통한 로그 접근을 차단하도록 검사합니다. 프로젝트 이동, 별도 로그 위치, 앱의 로그 형식 변경이 있으면 일부 기록의 수집이 제한될 수 있습니다.
- 보고서마다 수집 기준 시각을 기록합니다. 기준 이후 이벤트는 다음 보고서 요청에 반영하고, 보충 기록 수정 직후에는 저장된 상태를 재사용합니다. 로컬 Codex 로그에 없는 ChatGPT 대화는 사용자가 근거를 제공해야 참고할 수 있습니다.
- 응답별 토큰은 응답 ID로 중복을 제거합니다. 구형 로그는 마지막 유효 누계를 프로젝트 전체에 한 번 반영합니다. 캐시와 추론은 별도 수치로 표시하며 총합에 다시 더하지 않습니다. 상위 호출과 내부 호출은 각각 집계하고 더하지 않습니다. 명령 출력이 요약되거나 연결 근거가 없으면 해당 내부 호출은 확인 불가입니다.
- 로컬 JSONL의 고정 보존 기간은 확인 불가입니다. Codex는 보관할 때 로그를 보관 폴더로 이동할 수 있고 대화 삭제 시 파일을 영구 삭제할 수 있습니다. 장기 작업은 한 주나 큰 기능이 끝났을 때 같은 자연어로 중간 보고서를 갱신하고, 보관이 필요하면 `study/`를 접근이 제한된 로컬 위치에 백업하세요. 이미 수집된 상태 파일은 원본 로그가 사라진 뒤에도 남습니다. [Codex 로그 보관과 대화 삭제 문서](https://learn.chatgpt.com/docs/app-server#archive-a-thread)

## 4. 공유 전 검토와 재사용

`study/`와 `results/`의 자료는 Git에서 기본 제외됩니다. `results/README.md`와 `results/study-timer/`의 `index.html`, `style.css`, `timer.js`는 저장할 수 있습니다. 다른 결과물을 저장하려면 소스와 민감 정보를 먼저 검토한 뒤 `.gitignore`에서 해당 폴더를 열고, 폴더 내용을 다시 제외한 다음 검토를 마친 파일 경로만 `!` 예외로 추가하세요. `git status --short --untracked-files=all`과 `git check-ignore -v -- <경로>`로 적용 범위를 확인하세요.

자동 마스킹은 일반적인 키·이메일·전화번호 등을 가리지만 문맥에만 드러나는 개인정보도 있으니 공유 전 검토가 필요합니다. 추가로 가릴 문자열은 `study/MASK.local.txt`에 한 줄씩 넣고 보고서를 다시 생성하세요. 해당 파일은 로컬에서만 관리하세요. 검사 명령은 파일명과 후보 건수만 보여 줍니다.

~~~powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Test-StudyPrivacy.ps1
~~~

GitHub 저장 후보, Notion 포트폴리오와 HTML 발표 자료에 재사용할 근거, 첫 커밋 전 확인 사항은 [공유 준비 안내](docs/study/README.md)에 있습니다. Notion 정리와 HTML 발표 자료 제작은 후속 단계입니다. Discord에는 사용자가 완성된 Notion 페이지 링크나 HTML 발표 파일 또는 실행 링크를 직접 공유합니다.

새 프로젝트로 옮길 때는 `AGENTS.md`, `.gitignore`, `scripts/`, `.agents/skills/ai-study-report/`를 복사하세요. 기존 파일이 있으면 해당 규칙을 합치세요. `results/README.md`와 `docs/study/README.md`는 필요에 따라 가져갈 수 있습니다. 새 프로젝트의 기록 폴더는 첫 요청에서 생성됩니다. 기존 프로젝트의 상태 파일이나 원본 로그를 가져갈 필요가 없습니다.

테스트 데이터와 실제 로그 미리보기 검사 명령은 다음과 같습니다.

~~~powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Test-StudyLog.ps1 -RealLogs
~~~
