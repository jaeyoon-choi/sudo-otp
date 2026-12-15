#!/bin/bash
# Install claude-sudo for the current user:
#   - claude-sudo and sudo-askpass in ~/.local/bin
#   - /usr/local/sbin/claude-sudo-root, its sudoers rules and /run directory
#   - a "Bash(sudo *)" ask rule in Claude Code's settings.json
#
# Run it as your user: bash install.sh
# The root part asks for the sudo password once, in the terminal or, without
# one, in a window on the desktop. Running it again updates the files and keeps
# the OTP key. Pair a phone afterwards with "claude-sudo setup".
set -euo pipefail
PATH=$PATH:/usr/local/sbin:/usr/sbin:/sbin

here=$(cd "$(dirname "$0")" && pwd)
bindir=$HOME/.local/bin
settings=${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json
user=$(id -un)

die() {
	echo "install.sh: $*" >&2
	exit 1
}

[ "$(id -u)" -ne 0 ] || die "run as your user, not root"
[[ $user =~ ^[a-z_][a-z0-9_-]*$ ]] || die "unsupported user name: $user"
for c in python3 qrencode visudo systemd-run systemctl systemd-tmpfiles sudo jq xdg-terminal-exec; do
	command -v "$c" >/dev/null || die "$c is required"
done
v=$(sudo -V | sed -n 's/^Sudo version \([0-9.]*\).*/\1/p')
[ "$(printf '%s\n' 1.9.1 "$v" | sort -V | head -1)" = 1.9.1 ] ||
	die "sudo 1.9.1 or later is required for @includedir (found ${v:-unknown})"

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
chmod 755 "$stage"
sed "s/@OWNER@/$user/" "$here/claude-sudo-root" >"$stage/claude-sudo-root"
cat >"$stage/90-claude-sudo" <<'EOF'
# Rules that claude-sudo-root writes while claude-sudo is on. /run is emptied at boot.
@includedir /run/claude-sudo
EOF
cat >"$stage/91-claude-sudo-otp" <<EOF
# A phone OTP code turns claude-sudo on. The helper's other commands need the password.
Cmnd_Alias CLAUDE_SUDO_OTP = /usr/local/sbin/claude-sudo-root otp *, /usr/local/sbin/claude-sudo-root off
$user ALL=(root) NOPASSWD: CLAUDE_SUDO_OTP
EOF
echo 'd /run/claude-sudo 0755 root root -' >"$stage/claude-sudo.conf"

if sudo -n true 2>/dev/null; then
	as_root=(sudo -n)
elif [ -t 0 ]; then
	as_root=(sudo)
else
	as_root=(env SUDO_ASKPASS="$here/sudo-askpass" sudo -A)
fi
"${as_root[@]}" sh -euc '
	s=$1
	grep -Eq "^[[:space:]]*[@#]includedir[[:space:]]+/etc/sudoers\.d" /etc/sudoers ||
		{ echo "install.sh: /etc/sudoers does not include /etc/sudoers.d" >&2; exit 1; }
	install -D -m 755 -o root -g root "$s/claude-sudo-root" /usr/local/sbin/claude-sudo-root
	install -d -m 700 -o root -g root /var/lib/claude-sudo
	install -m 644 -o root -g root "$s/claude-sudo.conf" /etc/tmpfiles.d/claude-sudo.conf
	systemd-tmpfiles --create /etc/tmpfiles.d/claude-sudo.conf
	# sudo skips names that contain a dot, so the .new files are never read.
	# visudo runs as root here: the rule in /run/claude-sudo is readable only by root.
	for f in 90-claude-sudo 91-claude-sudo-otp; do
		install -m 440 -o root -g root "$s/$f" "/etc/sudoers.d/.$f.new"
		visudo -cqf "/etc/sudoers.d/.$f.new" ||
			{ rm -f /etc/sudoers.d/.*.new; echo "install.sh: $f does not pass visudo" >&2; exit 1; }
	done
	for f in 90-claude-sudo 91-claude-sudo-otp; do
		mv -f "/etc/sudoers.d/.$f.new" "/etc/sudoers.d/$f"
	done
	if ! visudo -cq; then
		rm -f /etc/sudoers.d/90-claude-sudo /etc/sudoers.d/91-claude-sudo-otp
		echo "install.sh: sudoers check failed, so the claude-sudo rules were removed" >&2
		exit 1
	fi
	if [ -s /var/lib/claude-sudo/totp.key ]; then echo "OTP key: kept"; else echo "OTP key: none yet"; fi
' sh "$stage"

install -D -m 755 "$here/claude-sudo" "$bindir/claude-sudo"
install -D -m 755 "$here/sudo-askpass" "$bindir/sudo-askpass"

mkdir -p "$(dirname "$settings")"
[ -s "$settings" ] || echo '{}' >"$settings"
if ! jq -e '(.permissions.ask // []) | index("Bash(sudo *)")' "$settings" >/dev/null; then
	tmp=$(mktemp)
	jq '.permissions.ask = ((.permissions.ask // []) + ["Bash(sudo *)"])' "$settings" >"$tmp"
	cat "$tmp" >"$settings"
	rm -f "$tmp"
	echo "Added Bash(sudo *) to permissions.ask in $settings"
fi

case ":$PATH:" in
*":$bindir:"*) ;;
*) echo "Note: $bindir is not on PATH" ;;
esac
echo "Installed. Pair a phone with: claude-sudo setup"
