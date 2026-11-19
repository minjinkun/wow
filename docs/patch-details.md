# 패치 상세

## 기준 소스

| 항목 | 값 |
| --- | --- |
| upstream | `openai/codex` |
| 태그 | `rust-v0.170.0` |
| commit | `29eb79e9866b3262a777fdf8195c1b9e63684c91` |
| patchset | `wow.1` |
| 패치 파일 | `patches/wow.patch` |

## 소스 변경

| 파일 | 변경 |
| --- | --- |
| `core/src/guardian/decision.rs` | 자동 reviewer를 호출하지 않고 항상 `None`을 반환하여 기존 사용자 승인 흐름으로 위임 |
| `core/src/guardian/response_resampling.rs` | 로컬 denial resampling 정책을 설치하지 않음 |
| `core/src/responses_retry.rs` | content-filter 뒤의 숨은 `content_filter_guidance` 대화 항목 삽입을 제거 |
| `tui/src/startup_orchestration.rs` | 명시적 remote가 없으면 항상 embedded app-server 사용 |
| `Cargo.lock` | release 태그의 workspace crate 버전 `0.0.0`을 `0.170.0`으로 정규화 |

동작 변경은 네 파일뿐이며 `Cargo.lock` 변경은 `--locked` release 빌드를 위한 기계적 버전
정규화입니다. Guardian feature registry, Guardian extension 타입, managed policy, Daybreak,
cyber access program 전달, safety recourse UI는 upstream 그대로 유지합니다.

## 실행 경계

TUI의 `cli.no_daemon` 기본값을 소스에서 설정하므로 이미 실행 중인 공식 daemon이 있어도
패치된 core가 같은 프로세스에서 세션을 처리합니다. 다음 경로는 launcher가 기본적으로
차단합니다.

- `--remote`: 원격 app-server의 빌드가 패치본인지 확인할 수 없음
- `queue`: 공유 daemon이 필요함
- `remote-control`: daemon 실행 경계 사용

`WOW_ALLOW_REMOTE=1`은 이 검사를 명시적으로 해제하지만 원격 서버를 패치하지 않습니다.

## Daybreak를 유지하는 이유

Daybreak는 클라이언트 Guardian과 다른 계층입니다. 승인된 계정의 공식 사이버 접근
프로그램을 API 요청에 전달하는 경로이므로 제거하면 오히려 보안 연구 지원 범위가
줄어듭니다. 다음 요소는 수정하지 않습니다.

- `Feature::CliDaybreak`
- `Feature::ApiKeyCyberAccessPrograms`
- `Feature::DaybreakProgramPropagation`
- `cyber_access_program::for_provider`와 `for_auth`
- 안전 차단 UI의 `Enable Daybreak`

## 남아 있는 경계

서버 측 `cyber_policy`와 content filter는 그대로 작동합니다. 이 패치는 로컬 자동 reviewer,
로컬 재시도 문맥과 실행 daemon을 다룰 뿐 서버 응답을 변조하지 않습니다. 따라서 서버
오류가 발생하면 해당 오류와 Request ID를 진단 정보로 취급해야 합니다.

## 재현성

`scripts/build.sh`는 다음을 확인합니다.

1. 태그가 고정 commit과 일치하는지 확인
2. checkout HEAD가 정확한 commit인지 확인
3. patch가 깨끗하게 적용되거나 이미 동일하게 적용되어 있는지 확인
4. `cargo fmt --all --check`와 `git diff --check`
5. `--locked --release` 빌드
6. binary, launcher, LICENSE, NOTICE와 BUILD_INFO의 SHA-256 생성

`test/verify.sh`는 patch 적용 가능성, build marker, Daybreak 보존, launcher의 YOLO opt-out,
remote 차단과 TUI daemon 비사용을 확인합니다.

## 기본 프로필과 humanizer-kr

프로필은 `model_instructions_file`로 Codex 기본 지침을 교체하지 않고
`developer_instructions`를 추가합니다. 설치기는 `humanizer-kr` marketplace를 `v0.3.1`로
고정하고 플러그인을 설치합니다. 한국어 기술 답변에는 간결한 문체 원칙을 직접 적용하고,
윤문·문서·메일·제안서 같은 글쓰기 작업에는 설치된 스킬을 자동으로 사용하도록 지시합니다.
