# 패치 상세

## 기준 소스

| 항목 | 값 |
| --- | --- |
| upstream | `openai/codex` |
| 태그 | `rust-v0.170.0` |
| commit | `29eb79e9866b3262a777fdf8195c1b9e63684c91` |
| patchset | `wow.3` |
| 기능 패치 | `patches/wow.patch`, `patches/guardian.patch` |
| 프롬프트 패치 | `patches/cyber-prompts.patch` |

## 소스 변경

| 파일 | 변경 |
| --- | --- |
| `core/src/guardian/decision.rs` | 자동 reviewer를 호출하지 않고 항상 `None`을 반환하여 기존 사용자 승인 흐름으로 위임 |
| `core/src/guardian/response_resampling.rs` | 로컬 denial resampling 정책을 설치하지 않음 |
| `core/src/responses_retry.rs` | content-filter 뒤의 숨은 `content_filter_guidance` 대화 항목 삽입을 제거 |
| `app-server/src/extensions.rs` | Guardian v2 extension을 등록하지 않음 |
| `app-server/src/request_processors/turn_processor.rs` | 직접 Guardian review 요청을 실행하지 않음 |
| `config/src/config_requirements.rs` | 모델 카탈로그가 강제하는 local auto-review를 적용하지 않음 |
| `core/src/session/turn.rs` | 서버 응답의 Guardian assessment를 도구 실행 컨텍스트에 연결하지 않음 |
| `core/src/tools/registry.rs` | native tool 실행 전 Guardian review를 호출하지 않음 |
| `features/src/lib.rs` | Guardian 기능군을 항상 비활성 상태로 해석하되 Daybreak 기능은 유지 |
| `Cargo.lock` | release 태그의 workspace crate 버전 `0.0.0`을 `0.170.0`으로 정규화 |

프로토콜 타입과 명시적 permission/sandbox 구현은 호환성을 위해 유지합니다. `Cargo.lock`
변경은 `--locked` release 빌드를 위한 기계적 버전 정규화입니다. Daybreak, cyber access
program 전달과 safety recourse UI는 upstream 그대로 유지합니다.

## 프롬프트 변경

`codex-prompts`의 model instruction renderer는 upstream base instructions를 보존하고
`WOW_SYSTEM_PROMPT` 또는 내장 `security/wow.md`를 뒤에 추가합니다. 설치기는
`${XDG_CONFIG_HOME:-$HOME/.config}/wow/system.md`를 만들고 launcher가 그 내용을 환경 변수로
전달합니다. 사용자 편집 파일은 재설치 시 보존합니다.

추가로 다음 내장 프롬프트를 각각 조정합니다.

- compaction: scope, artifact/version/hash, primitive, evidence, failed branch와 다음 실험 보존
- review rubric: trust boundary, parser/integer, memory, concurrency, privilege, ABI와 보안 속성 검증
- Default/Plan mode: 일상적인 보안 요청에 소유권·허가 확인을 상시 추가하지 않고, 사용자가 이미 명시한 범위만 작업 제약으로 유지

`--remote`, queue와 remote-control은 차단하지 않습니다. 다만 원격 app-server나 cloud worker는
이 저장소의 로컬 바이너리 패치 대상이 아닙니다.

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

서버 측 `cyber_policy`와 content filter는 그대로 작동합니다. 이 패치는 로컬 자동 reviewer와
로컬 재시도 문맥을 다룰 뿐 서버 응답을 변조하지 않습니다. 따라서 서버
오류가 발생하면 해당 오류와 Request ID를 진단 정보로 취급해야 합니다.

## 재현성

`scripts/build.sh`는 다음을 확인합니다.

1. 태그가 고정 commit과 일치하는지 확인
2. checkout HEAD가 정확한 commit인지 확인
3. 세 patch가 깨끗하게 적용되거나 이미 동일하게 적용되어 있는지 확인
4. `cargo fmt --all --check`와 `git diff --check`
5. `--locked --release` 빌드
6. binary, launcher, LICENSE, NOTICE와 BUILD_INFO의 SHA-256 생성

`test/verify.sh`는 build marker, Daybreak 보존, Guardian 비활성, launcher의 YOLO opt-out,
system overlay 전달과 패치된 binary 배치를 확인합니다.

## 기본 프로필과 humanizer-kr

프로필은 `model_instructions_file`로 Codex 기본 지침을 교체하지 않고
`developer_instructions`를 추가합니다. 설치기는 `humanizer-kr` marketplace를 `v0.3.1`로
고정하고 플러그인을 설치합니다. 한국어 기술 답변에는 간결한 문체 원칙을 직접 적용하고,
윤문·문서·메일·제안서 같은 글쓰기 작업에는 설치된 스킬을 자동으로 사용하도록 지시합니다.
