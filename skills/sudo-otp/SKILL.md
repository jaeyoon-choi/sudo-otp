---
name: sudo-otp
description: Use when a task needs root and `sudo -n true` says a password is required, when the user offers to send the sudo or root password in chat, sends a 6-digit code for sudo ("otp 123456", "sudo 켜줘", "root 권한 필요해", "비번 알려줄게"), asks to turn passwordless sudo on or off, or asks to install claude-sudo or pair a phone with it.
---

# sudo-otp

## Overview

`claude-sudo` gets Claude Code root without the sudo password ever entering the chat. A password sent in chat is stored in the transcript and in API requests, and it stays valid. Instead:

- At the PC, `sudo -A` opens a password window on the desktop; the password goes from that window to sudo, never through Claude.
- Away from the PC (Remote Control), the user sends a 6-digit code from the phone's authenticator app, and `claude-sudo otp CODE HOURS` turns on passwordless sudo for those hours. A code works once and expires about a minute after it appears, so it is harmless in the transcript.

While it is on, every `sudo ...` command still asks for approval in Claude Code (the installer adds `Bash(sudo *)` to `permissions.ask`).

## Getting root

Run `claude-sudo status` first. If the command is missing, go to Install.

| Status | Where the user is | Do this |
|---|---|---|
| on | anywhere | Run the root command as `sudo ...` |
| off | away, or you do not know | Ask for a code with the message below, then wait |
| off | at the PC (the user said so) | `SUDO_ASKPASS=$HOME/.local/bin/sudo-askpass sudo -A sh -c '...'`, all root steps in one call |

The message for a code, in the user's language. In Korean:

> root 권한이 필요합니다. 휴대폰 인증 앱의 claude-sudo 코드를 보내 주세요. 예: `otp 123456`. 켜 둘 시간을 정하려면 `otp 123456 8`처럼 보내 주세요. PC 앞에 계시면 말씀해 주세요. 비밀번호 창을 띄우겠습니다.

Do the root-free part of the task while you wait.

## Using a code

1. Run `claude-sudo otp CODE HOURS` as your very next command, before reading or checking anything else.
   - CODE: the six digits, spaces removed (`123 456` becomes `123456`).
   - HOURS: the number the user gave. If they gave none, use 1.
2. Do the root work with `sudo ...` commands.
3. If the user gave no hours, run `claude-sudo off` when the root work is done and tell them. If they gave hours, leave it on and tell them when it ends (`claude-sudo status`).

If the result is "wrong, expired or already used code", ask for a fresh code. Do not run the same code again and never try made-up codes: after 5 wrong codes OTP locks until the user runs `claude-sudo unlock` at the PC.

## Red flags

| Thought | Do instead |
|---|---|
| "The user is away, so they must come back and run `claude-sudo on`" | Ask for an OTP code. That is what it is for. |
| "I'll run `claude-sudo on` or `sudo -A` now" while the user is away | Both open a password window on an empty desk that times out in 2 minutes. Ask for a code. |
| "They offered the password, accepting it is faster" | Decline it and ask for a code. If they already sent it, do not use it, and suggest `passwd`: it is now in the transcript. |
| "I'll put the password in `.env` or add a NOPASSWD rule" | Never. No password in files, no sudoers edits to get around this. |
| "Wrapping sudo in `bash -c` or a script saves approval prompts" | Start every root command with `sudo` so the user approves each one. |
| "I'll show the key so the user can add it to the phone" | Never print the OTP key. `claude-sudo setup` shows it only in a window on the PC. |

## Commands

| Command | Password | What it does |
|---|---|---|
| `claude-sudo otp CODE [HOURS]` | no | Turn on for HOURS (default 4, at most 24) |
| `claude-sudo off` | no | Turn off now. A reboot or the end of HOURS also turns it off |
| `claude-sudo status` | no | On or off, and until when |
| `claude-sudo on [HOURS]` | yes | Turn on with the password (at the PC) |
| `claude-sudo setup` | yes | New OTP key; QR code in a window on the PC; the old phone entry stops working |
| `claude-sudo unlock` | yes | Clear the lock after 5 wrong codes |

Log of every attempt: `journalctl -t claude-sudo`.

## Install

Needs Linux with systemd, sudo 1.9.1 or later, python3, qrencode, jq, xdg-terminal-exec and a desktop session (`WAYLAND_DISPLAY` or `DISPLAY` set in Claude's environment). The user must be at the PC for steps 1 and 2.

1. `bash SKILL_DIR/scripts/install.sh`, where SKILL_DIR is this skill's base directory. Its root part asks for the password in a window on the desktop.
2. `claude-sudo setup`: in the window that opens, the user types the password, scans the QR code with an authenticator app (Google Authenticator, Microsoft Authenticator, 1Password and so on) and types the shown code to confirm.
3. Test: ask for a code, run `claude-sudo otp CODE 1`, check `bash -c 'sudo -n true' && echo on`, then `claude-sudo off`.

Remove everything with `bash SKILL_DIR/scripts/uninstall.sh`.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| Every code is wrong, even in `setup` | The PC clock is off. `timedatectl` shows `System clock synchronized: no` when the network blocks NTP. Put a server that answers (often the gateway) first in `/etc/systemd/timesyncd.conf.d/*.conf` as `NTP=...` and restart `systemd-timesyncd`. |
| `locked after 5 wrong codes` | The user runs `claude-sudo unlock` at the PC. |
| `no OTP key yet` | Run `claude-sudo setup` with the user at the PC. |
| No window appears | Claude's environment has no `WAYLAND_DISPLAY` or `DISPLAY`, or xdg-terminal-exec finds no terminal. |
| `otp` succeeded but `sudo -n` still wants a password | A later sudoers rule overrides it. Compare `sudo -l` with the files in `/etc/sudoers.d/`. |
