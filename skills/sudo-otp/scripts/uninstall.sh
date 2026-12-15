#!/bin/bash
# Remove claude-sudo: the root helper and its OTP key, the sudoers rules, and
# the two commands in ~/.local/bin. The "Bash(sudo *)" ask rule in Claude
# Code's settings.json stays; remove it by hand if you no longer want it.
set -euo pipefail
PATH=$PATH:/usr/local/sbin:/usr/sbin:/sbin

here=$(cd "$(dirname "$0")" && pwd)

if sudo -n true 2>/dev/null; then
	as_root=(sudo -n)
elif [ -t 0 ]; then
	as_root=(sudo)
else
	as_root=(env SUDO_ASKPASS="$here/sudo-askpass" sudo -A)
fi
"${as_root[@]}" sh -euc '
	rm -f /etc/sudoers.d/90-claude-sudo /etc/sudoers.d/91-claude-sudo-otp
	systemctl stop claude-sudo-expire.timer 2>/dev/null || true
	rm -rf /run/claude-sudo /var/lib/claude-sudo
	rm -f /usr/local/sbin/claude-sudo-root /etc/tmpfiles.d/claude-sudo.conf
	visudo -cq
'
rm -f "$HOME/.local/bin/claude-sudo" "$HOME/.local/bin/sudo-askpass"
echo "Removed. Delete the claude-sudo entry in the phone's authenticator app."
