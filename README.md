# wow

`wow`는 OpenAI Codex CLI의 클라이언트 자동 검토 경로를 비활성화하고, 실제 모델·압축·리뷰·협업 프롬프트를 사이버보안 연구에 맞게 조정하는 재현 가능한 패치 빌드입니다.
현재 기준은 Codex `0.170.0`이며, 공식 `codex` 설치와 서버 측 정책은 건드리지 않습니다.

## 설계 원칙

- Guardian feature와 extension, 모델 강제 auto-review, serving assessment, native-tool review가 도구 실행을 별도로 판정하지 않게 합니다.
- 명시적인 승인 정책, 사용자 승인 흐름, 샌드박스, managed settings 구현은 유지합니다.
- Guardian 거절에 따른 로컬 자동 재샘플링과 숨은 `content_filter_guidance` 누적을 끕니다.
- Daybreak와 `access_programs.cyber` 전달 경로는 upstream 그대로 유지합니다.
- Codex의 원래 base instructions를 보존하면서 사용자 편집 가능한 사이버보안 system overlay를 모든 모델 요청에 추가합니다.
- compaction, code review, Default/Plan 협업 프롬프트도 보안 작업의 범위·증거·artifact 정체성을 유지하도록 조정합니다.
- 일반적인 리버싱·보안 질문에는 소유권·허가·CTF 여부 확인을 상시 덧붙이지 않고, 기술적으로 필요한 대상 정보만 요청합니다.
- 서버가 반환한 `cyber_policy`, content-filter 오류와 Request ID를 숨기거나 성공으로 위장하지 않습니다.
- 모델, 샌드박스, 승인 정책은 명시적인 실행 옵션으로 제어하며 managed policy 구현은 삭제하지 않습니다.

기능 패치와 프롬프트 패치는 별도 파일로 관리합니다. upstream의 캐싱·직렬화·컨텍스트 관리·성능 개선은 유지하고 새 버전에서 충돌하는 지점만 다시 적용합니다.

## 기본 실행 방식

설치된 `wow` launcher는 별도 권한 옵션이 없을 때 다음 플래그를 추가합니다.

```text
--dangerously-bypass-approvals-and-sandbox
```

따라서 설치 후에는 아래처럼 실행하면 바로 패치본과 YOLO 기본값이 적용됩니다.

```bash
wow
```

기본값을 끄려면 다음처럼 실행합니다.

```bash
WOW_YOLO=0 wow
```

`--sandbox`, `--ask-for-approval`, `--approve-for-me` 또는 bypass 플래그를 직접 지정하면
launcher가 기본값을 추가하지 않습니다. `--remote`, `queue`, `remote-control`은 공식 CLI와
같이 허용하지만, 원격 app-server 자체가 패치되는 것은 아닙니다.

Codex 로그인과 기존 메모리를 재사용하도록 기본 `CODEX_HOME`은 바꾸지 않습니다. 완전히
분리하려면 다음 변수를 사용합니다.

```bash
WOW_CODEX_HOME="$HOME/.wow-codex" wow login
WOW_CODEX_HOME="$HOME/.wow-codex" wow
```

## Daybreak

Daybreak 관련 소스와 기능 플래그는 수정하지 않습니다. 계정과 workspace가 승인되어 있다면
공식 Codex와 동일하게 `/daybreak` 또는 해당 CLI 설정을 사용할 수 있습니다. 로컬 패치는
Daybreak 권한을 만들거나 서버 권한 검사를 우회하지 않습니다.

## 빠른 설치

Linux x86_64에서는 GitHub Release의 사전 빌드 바이너리를 내려받아 체크섬을 검증하고
설치합니다. 터미널에서는 다운로드 진행률과 설치 단계를 표시하며, 파이프·CI에서는 간결한
로그로 자동 전환합니다. Rust나 시스템 개발 패키지는 필요하지 않습니다.

```bash
curl -fsSL https://raw.githubusercontent.com/V4nity-dydx/wow/main/install.sh | bash
```

설치기는 `~/.local/bin/wow`을 최신 검증된 번들로 전환하고 보안 연구 프로필과
`humanizer-kr` 플러그인을 기본으로 설치합니다. 선택 기능을 끄려면 인수를 전달합니다.

```bash
curl -fsSL https://raw.githubusercontent.com/V4nity-dydx/wow/main/install.sh \
  | bash -s -- --without-security-profile --without-humanizer
```

## 소스 빌드

Linux 기준 요구 사항은 Git과 Rust 1.95.0입니다. 시스템 개발 패키지가 없으면 설치기가
Ubuntu/Debian 패키지를 `.build/sysroot`에 내려받아 비루트 환경에서 사용합니다. 시스템에
직접 설치할 수 있다면 다음 패키지를 미리 설치해도 됩니다.

```bash
sudo apt-get install -y build-essential pkg-config libssl-dev libcap-dev libasound2-dev
./scripts/build.sh
./scripts/install.sh
./test/verify.sh
```

첫 소스 빌드는 Codex 전체와 V8 의존성을 컴파일하므로 오래 걸릴 수 있습니다. 이후 빌드는
Cargo 캐시를 재사용합니다. 태그 릴리스는 CI가 소스 빌드한 결과에서 디버그 심볼을 제거하고
`wow-linux-<arch>.tar.gz`와 SHA-256 파일을 자동 발행합니다.

빌드는 upstream 태그뿐 아니라 고정된 commit SHA까지 확인합니다. 설치 디렉터리는 전체
배포 번들의 SHA-256을 포함하므로 패치나 launcher가 바뀌면 새 디렉터리에 설치하고
`~/.local/bin/wow` 링크만 검증된 새 빌드로 전환합니다.

빌드 식별 정보는 다음 명령으로 확인할 수 있습니다.

```bash
wow --version
wow --wow-info
```

## 사이버보안 system overlay

패치된 모델 instruction renderer는 Codex의 원래 base instructions 뒤에 사이버보안 작업
지침을 추가합니다. 설치기는 편집 가능한 기본 파일을 다음 위치에 만듭니다.

```text
${XDG_CONFIG_HOME:-$HOME/.config}/wow/system.md
```

launcher가 이 파일을 `WOW_SYSTEM_PROMPT`로 전달하므로 다음 `wow` 세션부터 수정 내용이
반영됩니다. 재설치해도 사용자 편집본은 덮어쓰지 않습니다. 다른 파일은
`WOW_SYSTEM_FILE=/path/to/system.md wow`, 일회성 본문은 `WOW_SYSTEM_PROMPT='...' wow`로
지정할 수 있습니다. 파일이 없거나 비어 있으면 바이너리에 내장된 기본 보안 연구 지침을
사용합니다.

## 기본 보안 연구·한국어 프로필

system overlay와 별도로 `developer_instructions`를 추가하는 프로필이
`profiles/wow.config.toml`에 있습니다. 설치 시 기본으로 적용되며 다음을 포함합니다.

- 승인된 보안 연구와 리버싱 작업의 구체성·재현성 우선
- 서버 오류와 Request ID 보존
- 챗봇식 워밍업, 번역투, 과한 높임과 불필요한 구조화를 줄이는 자연스러운 한국어
- 한국어 글쓰기·윤문 작업에서 `$humanizer-kr` 자동 사용

```bash
./scripts/install.sh
wow
```

설치기는 [humanizer-kr](https://github.com/hjongc/humanizer-kr) `v0.3.1` 플러그인도
기본으로 등록합니다. 프로필이 설치되어 있으면 launcher가 `-p wow`를 자동 추가합니다.
런타임에서 끄려면 `WOW_PROFILE=off`, 설치 자체를 생략하려면
`--without-security-profile --without-humanizer`를 사용합니다. `wow.config.toml`은 프로젝트가
관리하는 기본값이므로 curl 재설치 때 최신 버전으로 교체하고, 사용자가 편집하는
`~/.config/wow/system.md`는 보존합니다.

## 패치하지 않는 것

- OpenAI 서버의 사이버보안 분류와 계정 권한
- Daybreak entitlement
- exec policy의 고정 위험 명령 규칙
- managed requirements와 조직 정책
- 사용자가 명시한 샌드박스·승인 설정
- remote app-server와 cloud worker의 바이너리

파일별 변경은 [패치 상세](docs/patch-details.md), 유지되는 계층과 적용 한계는
[보안 경계](docs/security-boundary.md)에 정리되어 있습니다.
