# sudo-otp

sudo-otp는 sudo 비밀번호를 채팅에 넣지 않고 Claude Code에 root 권한을 주는 Claude Code 스킬과 명령(`claude-sudo`)이다. PC 앞에서는 sudo가 데스크톱에 비밀번호 창을 띄우고, 사용자가 그 창에 직접 입력한다. 밖에서 Remote Control로 세션을 쓸 때는 휴대폰 인증 앱의 6자리 코드로 정해진 시간 동안 비밀번호 없는 sudo를 켠다. 켜져 있는 동안에도 Claude Code는 `sudo`로 시작하는 명령마다 승인을 묻는다.

## 채팅으로 보낸 비밀번호의 문제

Remote Control 채팅에 쓴 내용은 세션 기록 파일과 API 요청에 남는다. 비밀번호를 채팅으로 보내면 그 기록을 읽는 사람이나 프로그램이 언제든 그 비밀번호를 다시 쓸 수 있고, 같은 비밀번호를 쓰는 SSH 로그인 같은 다른 곳도 열 수 있다. OTP 코드는 한 번 쓰면 다시 쓸 수 없고 1분 정도 뒤에 만료되므로, 기록에 남아도 다시 쓸 수 없다.

## 설치

시스템 파일을 설치하는 단계와 휴대폰을 등록하는 단계는 PC 앞에서 한다. 설치 스크립트는 root 단계에서 sudo 비밀번호를 한 번 묻고, 터미널이 없으면 데스크톱에 비밀번호 창을 띄운다.

```
git clone https://github.com/jaeyoon-choi/sudo-otp ~/.claude/skills/sudo-otp
bash ~/.claude/skills/sudo-otp/skills/sudo-otp/scripts/install.sh
claude-sudo setup
```

`claude-sudo setup`은 비밀번호를 받은 뒤 QR 코드를 보여 준다. 휴대폰 인증 앱(Google Authenticator, Microsoft Authenticator, 1Password 등)으로 스캔하고, 앱에 뜬 코드를 입력하면 등록이 끝난다. Claude Code 안에서 실행하면 QR 코드는 PC 화면의 새 창에만 나오고 Claude의 출력에는 나오지 않는다.

`~/.claude/skills/`에 clone하면 Claude Code가 이 폴더를 플러그인으로 자동으로 읽는다. 스킬만 마켓플레이스로 설치하려면 다음 명령을 쓰고, 시스템 파일은 위의 `install.sh`로 따로 설치한다.

```
/plugin marketplace add jaeyoon-choi/sudo-otp
/plugin install sudo-otp@sudo-otp
```

설치 스크립트가 하는 일은 다음과 같다.

- `claude-sudo`와 `sudo-askpass`를 `~/.local/bin`에 복사한다.
- root 도우미 `/usr/local/sbin/claude-sudo-root`, sudoers 규칙 두 개, `/run/claude-sudo` 폴더를 만드는 tmpfiles 설정을 설치한다.
- Claude Code 설정(`~/.claude/settings.json`)의 `permissions.ask`에 `Bash(sudo *)`를 추가한다. 이 규칙 때문에 Claude Code가 sudo 명령마다 승인을 묻는다.

다시 실행하면 파일을 새로 고치고 등록한 OTP 키는 그대로 둔다. 모두 지우려면 `bash ~/.claude/skills/sudo-otp/skills/sudo-otp/scripts/uninstall.sh`를 실행한다.

## 사용

밖에 있을 때 Claude가 root 권한이 필요하면 코드를 요청한다. 사용자는 인증 앱에 뜬 코드를 `otp 123456`처럼 보낸다. 시간을 함께 보내면(`otp 123456 8`) 그 시간 동안 켜 두고, 시간을 빼면 1시간만 켠 뒤 작업이 끝날 때 Claude가 끈다. PC 앞에 있으면 그렇다고 말하면 되고, 그러면 Claude가 비밀번호 창을 띄운다.

명령을 직접 쓸 수도 있다.

| 명령 | 비밀번호 | 하는 일 |
|---|---|---|
| `claude-sudo otp CODE [HOURS]` | 필요 없음 | HOURS 동안 켠다(기본 4시간, 최대 24시간) |
| `claude-sudo off` | 필요 없음 | 바로 끈다. 시간이 다 되거나 재부팅해도 꺼진다 |
| `claude-sudo status` | 필요 없음 | 켜져 있는지와 끝나는 시각을 보여 준다 |
| `claude-sudo on [HOURS]` | 필요 | 비밀번호로 켠다(PC 앞에서) |
| `claude-sudo setup` | 필요 | 새 OTP 키를 만들고 QR 코드를 보여 준다. 이전에 등록한 휴대폰 항목은 더는 쓸 수 없다 |
| `claude-sudo unlock` | 필요 | 틀린 코드 5번으로 걸린 잠금을 푼다 |

성공, 실패, 잠금은 모두 시스템 로그에 남는다. `journalctl -t claude-sudo`로 볼 수 있다.

## 보호 범위와 한계

sudo를 켜려면 Remote Control 채팅을 쓸 수 있는 claude.ai 계정과 등록한 휴대폰이 함께 필요하다. 코드는 한 번만 쓸 수 있고, 틀린 코드가 5번 들어오면 OTP로 켜는 기능이 잠긴다. 잠금은 PC에서 비밀번호로만 풀린다. OTP 비밀키는 root만 읽을 수 있는 `/var/lib/claude-sudo/`와 휴대폰에만 있다.

켜져 있는 동안에는 Claude뿐 아니라 그 사용자로 도는 모든 프로그램이 비밀번호 없이 root가 된다. Claude Code의 승인 창도 Claude가 실행하는 명령 가운데 `sudo`로 시작하는 것만 잡으므로, 켜 두는 시간은 짧게 잡기를 권한다.

이미 그 사용자 권한으로 악성 프로그램이 돌고 있다면 이 도구로는 막지 못한다. 그 프로그램은 채팅에 입력된 코드를 Claude보다 먼저 쓰거나 켜질 때까지 기다릴 수 있다. 다만 이 경우는 비밀번호 방식도 막지 못한다. 악성 프로그램이 `sudo` 명령을 가짜로 바꿔 비밀번호를 가로챌 수 있기 때문이다.

서버에서 sudo에 OTP를 붙이는 PAM 모듈(pam_oath, Google Authenticator PAM)은 보통 비밀번호와 코드를 함께 요구한다. 이 도구는 원격에서 비밀번호를 안전하게 입력할 통로가 없으므로 코드 하나로 시간이 정해진 사용 기간을 연다. 이 때문에 휴대폰과 인증 앱의 잠금이 마지막 방어선이 된다. 인증 앱에 지문이나 얼굴 인식 잠금을 걸어 두기를 권한다.

## 동작 방식

`claude-sudo otp`는 `sudo -n /usr/local/sbin/claude-sudo-root otp CODE HOURS`를 실행한다. sudoers 규칙 `91-claude-sudo-otp`가 root 도우미의 `otp`와 `off`만 비밀번호 없이 허용하고, `setup`, `unlock`, 비밀번호로 켜는 `grant`는 비밀번호를 요구한다.

root 도우미는 RFC 6238 TOTP(SHA-1, 6자리, 30초 간격)로 코드를 확인한다. 휴대폰과 PC의 시계 차이를 감안해 60초 전부터 30초 뒤까지의 코드를 받고, 마지막으로 쓴 코드의 시간 구간과 그 이전 구간의 코드는 거부한다. 동시에 여러 번 호출되어도 파일 잠금 때문에 한 번에 하나씩 확인한다.

코드가 맞으면 도우미는 `/run/claude-sudo/remote`에 `사용자 ALL=(ALL:ALL) NOPASSWD: ALL` 규칙을 쓰고, sudoers 규칙 `90-claude-sudo`가 이 폴더를 읽는다. systemd 타이머 `claude-sudo-expire`가 정해진 시간 뒤에 규칙 파일을 지운다. `/run`은 부팅할 때 비워지므로 재부팅해도 꺼진다.

예를 들어 사용자가 14:00에 `otp 123456 2`를 보내면, 도우미는 코드를 확인한 뒤 규칙 파일을 쓰고 16:00에 실행될 타이머를 건다. 그사이 `sudo -n true`는 비밀번호 없이 성공하고, 16:00에 타이머가 규칙 파일을 지우면 다시 비밀번호를 요구한다.

## 구성

| 경로 | 내용 |
|---|---|
| `.claude-plugin/` | 플러그인 정보(`plugin.json`)와 마켓플레이스 정보(`marketplace.json`) |
| `skills/sudo-otp/SKILL.md` | Claude가 root가 필요할 때 따르는 절차와 금지 사항 |
| `skills/sudo-otp/scripts/claude-sudo` | 사용자 명령 |
| `skills/sudo-otp/scripts/claude-sudo-root` | root 도우미. 코드 확인, 규칙 파일과 타이머 관리, OTP 키 생성 |
| `skills/sudo-otp/scripts/sudo-askpass` | `sudo -A`가 부르는 비밀번호 창 |
| `skills/sudo-otp/scripts/install.sh`, `uninstall.sh` | 설치와 제거 |

## 필요한 것

| 항목 | 쓰는 곳 |
|---|---|
| systemd를 쓰는 Linux | 만료 타이머, `/run` 폴더 생성 |
| sudo 1.9.1 이상 | sudoers의 `@includedir` |
| Python 3 | root 도우미. 표준 라이브러리만 쓴다 |
| qrencode | 등록용 QR 코드 |
| jq | 상태 표시, Claude Code 설정 수정 |
| xdg-terminal-exec와 데스크톱 세션 | 비밀번호 창과 등록 창. Claude의 환경에 `WAYLAND_DISPLAY`나 `DISPLAY`가 있어야 한다 |
| 휴대폰 TOTP 인증 앱 | 코드 생성 |

Omarchy(Arch Linux, Hyprland)에서 확인했다. 창은 `org.omarchy.terminal` 앱 ID로 열리고 Omarchy는 이 창을 띄움 창으로 보여 준다. 다른 앱 ID를 쓰려면 `CLAUDE_SUDO_APP_ID`를 설정한다.

## 알려진 문제

코드가 계속 틀렸다고 나오면 PC 시계를 먼저 확인한다. 네트워크가 외부 NTP를 막으면 `timedatectl`이 `System clock synchronized: no`를 보이고, 시계가 30초 넘게 어긋나면 맞는 코드도 거부된다. 이 경우 응답하는 NTP 서버(대개 공유기)를 `/etc/systemd/timesyncd.conf.d/` 아래 설정 파일의 `NTP=` 맨 앞에 넣고 `systemd-timesyncd`를 다시 시작한다.

## 라이선스

MIT
