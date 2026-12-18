# 개인 AI 스터디 기록 시스템

**v1.0.1** · [처음 사용하는 분을 위한 매뉴얼](docs/study/USER_GUIDE.md) · [설치 프로젝트용 안내와 작업별 집계 기준](docs/study/README.md)

## 다른 프로젝트에서 시작하기

설치 도구를 등록한 Windows PC에서 원하는 폴더를 Codex 프로젝트로 열고 **“기존 AI 스터디 자동화 시스템 적용해 줘.”**라고 요청하세요. 파일을 직접 복사하거나 Git을 초기화할 필요가 없습니다.

| 요청 | 처리 범위 |
| --- | --- |
| AI 스터디 자동화 시스템 설치 상태 확인해 줘. | 설치 버전, 원본 버전, 변경 예정 파일과 충돌 확인 |
| AI 스터디 자동화 시스템 업데이트해 줘. | 관리 파일과 두 규칙 구간만 갱신 |
| AI 스터디 보고서 정리해 줘. | 현재 프로젝트의 기록 수집과 보고서 작성 |
| Notion 포트폴리오 만들어 줘. | 기존 보고서와 결과물을 비공개 AI STUDY ARCHIVE에 연결 |
| AI 스터디 발표 자료 만들어 줘. | 오프라인 단일 HTML 발표 자료 제작 |

Git이 없는 프로젝트는 설치한 루트 폴더를 엽니다. 이 환경에서는 하위 폴더만 열면 상위의 세 Skill이 표시되지 않았습니다. 새 대화에도 설치용 Skill이 보이지 않으면 Codex를 재시작하고 `$ai-study-setup`을 선택한 뒤 요청하세요. 자연어로 선택할 수 있도록 Skill을 노출하고 실제 쓰기는 명시적 설치·업데이트 요청과 대상 경로 확인을 거쳐 실행합니다.

Windows용 Codex에서 웹사이트나 게임을 평소처럼 개발한 뒤, 발표 전에 **“AI 스터디 보고서 정리해 줘”**라고 요청하세요. Codex가 이 프로젝트의 로컬 세션 기록을 모아 상세 기록과 7분 발표용 보고서를 만듭니다. 별도 설치, API 키, 훅 승인은 필요하지 않습니다.

## 1. 요청하고 결과 보기

1. ChatGPT 데스크톱 앱의 Codex에서 이 프로젝트 폴더를 엽니다.
2. “AI 스터디 보고서 정리해 줘” 또는 “이번 프로젝트의 작업 기록을 정리해 줘”로 Markdown을 만듭니다. “AI 스터디 발표 자료 만들어 줘”로 [오프라인 HTML 발표](docs/study/README.md#html-발표-제작)를 요청할 수 있습니다.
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

GitHub 저장 후보, Notion 포트폴리오와 HTML 발표 자료에 재사용할 근거, 첫 커밋 전 확인 사항은 [공유 준비 안내](docs/study/README.md)에 있습니다. Notion 작업과 HTML 제작은 각각 요청할 때만 진행합니다. Discord에는 사용자가 완성된 Notion 페이지 링크나 HTML 발표 파일 또는 실행 링크를 직접 공유합니다.

독립 프로젝트는 [설치 및 사용 안내](docs/study/README.md#독립-프로젝트-설치)를 따르세요. 원본 기록, 상태, Git 이력, 인증정보, 타이머, 포트폴리오 이미지, 발표 원고와 결과물은 복제하지 않습니다.

테스트 데이터와 실제 로그 미리보기 검사 명령은 다음과 같습니다.

~~~powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Test-StudyLog.ps1 -RealLogs
~~~

## 5. 설치 도구 관리

### 사용자 등록

지원 대상은 Windows PowerShell 5.1과 로컬 고정 드라이브입니다. 새 PC에서는 이 원본 폴더에서 다음 명령으로 먼저 대상과 내용을 확인하세요. 두 번째 명령이 사용자 홈에 설치 도구를 등록합니다.

```powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Register-StudySetup.ps1
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Register-StudySetup.ps1 -Apply
```

전역 폴더 `$HOME/.agents/skills/ai-study-setup/`에는 SKILL.md, Invoke-StudySetup.ps1, Paths.ps1과 원본 루트를 가리키는 source.local.json을 둡니다. 같은 등록은 생략하며 다른 기존 내용은 덮어쓰지 않습니다. 원본 이동 시 자동 검색하지 않습니다. 사용자에게 정확한 새 위치를 확인한 뒤 해당 등록의 source.local.json 경로만 다시 연결하세요. 설치 도구 자체의 교체는 별도 검토가 필요합니다.

[공식 Skill 탐색 규칙](https://learn.chatgpt.com/docs/build-skills)에 따라 프로젝트 .agents/skills를 사용합니다. [AGENTS.md 우선순위](https://learn.chatgpt.com/docs/agent-configuration/agents-md)상 같은 위치의 AGENTS.override.md가 우선하므로 비어 있지 않으면 설치를 중단합니다. 기본 문서 합산 한도는 32 KiB이고 상위 지시나 별도 설정에 따라 남은 공간이 달라질 수 있습니다. [Codex 권한 설정](https://learn.chatgpt.com/docs/agent-approvals-security)에 따라 전역 등록과 프로젝트 .agents 쓰기에 일회성 승인이 필요할 수 있습니다.

### 직접 점검과 복구

아래 명령은 **대상 프로젝트 루트**에서 실행합니다. Status와 쓰기 옵션 없는 Install 및 Update는 미리보기입니다. 실제 적용할 때만 출력의 Target과 열린 프로젝트를 대조한 후 Install 또는 Update에 `-Apply -ExpectedRoot '<확인한 절대 경로>'`를 추가합니다.

```powershell
$tool = Join-Path $HOME '.agents\skills\ai-study-setup\Invoke-StudySetup.ps1'
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File $tool -Action Status
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File $tool -Action Install
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File $tool -Action Update
```

- 원본의 고정 목록은 setup/ai-study-setup/Paths.ps1에 있습니다. setup/release.json의 SHA-256은 변경 감지용입니다. 원본 자체는 신뢰할 수 있는 위치에서 관리하세요. UTF-8 문서와 관리 구간을 검증하고 교체 직전에 이전 파일의 해시를 다시 확인합니다.
- 쓰기 오류가 나면 이번 실행에서 변경한 파일을 역순으로 복구합니다. 동시에 다른 프로그램이 바꾼 파일은 덮어쓰지 않습니다. `Rollback incomplete`가 나오면 표시된 파일을 먼저 비교하세요. 강제 종료나 정전은 메모리 기반 복구 범위 밖입니다. 상태 확인 후 수동으로 검토하세요.
- 원본에서 배포 파일을 수정한 관리자는 변경 내용과 민감정보를 검토하고 `scripts/New-StudyRelease.ps1 -Version <이전보다 높은 X.Y.Z 버전>`으로 목록을 갱신한 뒤 아래 테스트를 실행합니다. 허용 목록 자체를 바꿀 때는 전역 설치 도구도 검토하세요. 대상 프로젝트는 명시적으로 업데이트할 때만 바뀝니다.

```powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Test-StudySetup.ps1
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy RemoteSigned -File .\scripts\Test-StudyLog.ps1
```

설치 검증은 원본 밖의 고유 임시 폴더에 가상 프로젝트를 만들고 삭제합니다. 실제 세션 수집이나 Notion 호출은 하지 않습니다.
