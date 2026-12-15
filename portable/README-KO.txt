WOW-LINUX USB 설치본
=====================

버전: WOW 0.177.4-wow.7 / Codex CLI 0.177.4
대상: 64비트 Intel/AMD Linux 또는 Windows WSL

[Windows + WSL에서 설치]

1. USB의 WOW-LINUX 폴더를 엽니다.
2. INSTALL-WOW.cmd를 더블클릭합니다.
3. 설치가 끝나면 RUN-WOW.cmd를 실행합니다.
4. 첫 실행에서 로그인이 필요하면 다음 명령을 실행합니다.

   ~/.local/bin/wow login

WSL이 없다면 관리자 PowerShell에서 먼저 다음 명령을 실행하고 재부팅합니다.

   wsl --install

[Linux에서 설치]

USB가 마운트된 위치에서 터미널을 열고 실행합니다.

   cd /USB/경로/WOW-LINUX
   bash verify.sh
   bash install.sh
   ~/.local/bin/wow login
   ~/.local/bin/wow

네트워크 연결 상태에서 humanizer-kr 플러그인까지 설치하려면:

   bash install.sh --online-plugins

[설치 위치]

실행 파일: ~/.local/bin/wow
런타임:    ~/.local/libexec/wow-0.177.4-wow.7-*
프로필:    ~/.codex/wow.config.toml
프롬프트:  ~/.config/wow/system.md

[주의]

- 이 USB 번들은 x86_64 전용입니다. ARM64 컴퓨터에서는 설치가 중단됩니다.
- 설치 파일은 SHA-256으로 검증됩니다.
- 기본 설치는 인터넷 연결 없이 작동합니다. 로그인과 플러그인 설치에는 인터넷이 필요합니다.
- WOW는 별도 권한 옵션이 없으면 full-access/YOLO 모드로 시작합니다.
- 기본값을 끄려면 다음처럼 실행합니다.

   WOW_YOLO=0 ~/.local/bin/wow

- OpenAI의 서버 권한, Daybreak 권한, 계정 정책은 변경하거나 우회하지 않습니다.

[파일 손상 검사]

Windows에서는 VERIFY-WOW.cmd를 더블클릭합니다.
Linux에서는 다음 명령을 실행합니다.

   bash verify.sh

결과가 "WOW USB package is valid."여야 합니다.
