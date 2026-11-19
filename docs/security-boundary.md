# 보안 경계

`wow`는 Codex 클라이언트의 Guardian 자동 검토가 모델 응답과 도구 호출을 별도로 판정하지 않게 만듭니다. 모델별 강제 auto-review, Guardian extension, serving assessment, native-tool review, denial resampling과 content-filter 뒤의 숨은 지침 삽입을 적용하지 않습니다. auto-review 요청 메타데이터와 MCP strict auto-review의 강제 거절도 제거하며, 사이버 모델 선택은 기존 권한 설정을 보존합니다. 서버 정책, 모델 동작, 운영체제 경계까지 바꾸는 패치는 아닙니다.

## 바이너리에 남아 있는 경계

- 명시적인 사용자 승인 정책과 승인 UI
- 파일·명령 샌드박스와 permission profile
- workspace trust, hooks, exec policy와 managed settings
- OpenAI 서버 정책, 계정 entitlement와 모델 자체 동작

이 항목들은 작업 주제를 다시 분류하는 Guardian 계층과 달리 명령·파일 변경의 권한과 피해 범위를 통제하거나 관리자가 정한 실행 경계를 적용하므로 구현을 유지합니다. `wow` launcher와 로컬 interactive/exec 진입점은 YOLO를 기본으로 사용하지만, 사용자가 권한 옵션을 명시하거나 `WOW_YOLO=0`을 설정하면 그 선택을 우선합니다.

## Daybreak

Daybreak는 제거 대상이 아닙니다. 계정과 workspace가 제공받은 사이버 접근 프로그램을 서버 요청에 전달하는 공식 경로이므로 기능 플래그, 선택 UI, 인증별 program resolution과 요청 propagation을 upstream 그대로 유지합니다. 이 패치는 Daybreak 자격을 만들거나 서버 권한 검사를 우회하지 않습니다.

## 변경할 수 없는 계층

서버 측 요청 분류, 계정 접근 등급, 사용 가능한 모델, API 차단, content filter와 원격 모델이 생성한 응답은 로컬 바이너리 패치로 변경되지 않습니다. 서버 오류가 발생하면 원래 오류와 Request ID를 유지하며, 로컬에서 성공으로 위장하거나 보류된 출력과 미완성 도구 호출을 복원하지 않습니다.

`--remote`, queue와 remote-control을 사용할 수 있지만 원격 app-server와 cloud worker의 바이너리는 이 저장소의 패치 대상이 아닙니다. 로컬 `wow` 프로세스에서 적용되는 동작과 원격 실행 경계를 구분해야 합니다.

## 프롬프트 경계

사이버보안 system overlay는 Codex의 원래 base instructions를 삭제하지 않고 뒤에 추가됩니다. 사용자 편집본은 `${XDG_CONFIG_HOME:-$HOME/.config}/wow/system.md`에 있으며 launcher가 `WOW_SYSTEM_PROMPT`로 전달합니다. compaction, review, Default/Plan mode 지침은 바이너리에 포함되므로 upstream 버전을 올릴 때 patch anchor와 테스트를 다시 검증합니다.
