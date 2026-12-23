#!/bin/sh
# Copyright 2026 Jeff Nelson
# Licensed under the Apache License, Version 2.0.
#
# The embedded post-deinstall script must keep the Ookla binary and results
# during `pkg upgrade` (PKG_UPGRADE set) and remove them on a real deinstall.
set -u
base=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
rc=0
fail() { echo "FAIL $1"; rc=1; }

# shellcheck disable=SC2016 # PHP code, not shell
php -r '$m = json_decode(stream_get_contents(STDIN), true); echo $m["scripts"]["post-deinstall"];' \
	<<EOT >"$tmp/post-deinstall.sh"
$(php "$base/pkg/gen-manifest.php" 0.0.0)
EOT
grep -q 'set -- pfSense-pkg-speedtest POST-DEINSTALL' "$tmp/post-deinstall.sh" || fail "phase not set"
grep -q 'PKG_UPGRADE' "$tmp/post-deinstall.sh" || fail "no PKG_UPGRADE guard"

# Run it with the destructive commands' paths redirected into $tmp.
sbox() {
	sed -e "s#/usr/local/share/pfSense-pkg-speedtest/db#$tmp/persistent#g" \
		-e "s#/usr/local/bin/php -f /etc/rc.packages#true#" \
		-e "s#/usr/local/libexec/speedtest#$tmp/libexec#g" \
		-e "s#/var/db/speedtest#$tmp/db#g" \
		-e "s#/var/run/speedtest#$tmp/run#g" "$tmp/post-deinstall.sh" >"$tmp/sbox.sh"
	mkdir -p "$tmp/persistent" "$tmp/libexec" "$tmp/db" "$tmp/run"
	: >"$tmp/libexec/ookla-speedtest"
	: >"$tmp/db/.remove-on-deinstall"
	: >"$tmp/persistent/.remove-on-deinstall"
}

sbox
(PKG_UPGRADE=true; export PKG_UPGRADE; sh "$tmp/sbox.sh") || fail "upgrade run failed"
[ -e "$tmp/libexec/ookla-speedtest" ] || fail "upgrade removed the Ookla binary"
[ -d "$tmp/db" ] || fail "upgrade wiped the data dir"

[ -d "$tmp/persistent" ] || fail "upgrade wiped persistent results"

# The self-updater's forced reinstall/rollback may not set PKG_UPGRADE; its lock must protect data too.
sbox
mkdir -p "$tmp/run/update.lock"
echo $$ >"$tmp/run/update.lock/pid"
(unset PKG_UPGRADE; sh "$tmp/sbox.sh") || fail "self-update run failed"
[ -e "$tmp/libexec/ookla-speedtest" ] || fail "self-update removed the Ookla binary"
[ -d "$tmp/db" ] || fail "self-update wiped the data dir"
[ -d "$tmp/run/update.lock" ] || fail "self-update removed the runtime dir"
# An interrupted update must not suppress a later real uninstall.
sh -c 'exit 0' &
dead=$!
wait "$dead"
echo "$dead" >"$tmp/run/update.lock/pid"
(unset PKG_UPGRADE; sh "$tmp/sbox.sh") || fail "stale lock run failed"
[ ! -e "$tmp/libexec/ookla-speedtest" ] && [ ! -d "$tmp/db" ] && [ ! -d "$tmp/run" ] ||
	fail "dead updater prevented uninstall cleanup"

sbox
(unset PKG_UPGRADE; sh "$tmp/sbox.sh") || fail "deinstall run failed"
[ ! -e "$tmp/libexec/ookla-speedtest" ] || fail "deinstall kept the Ookla binary"
[ ! -e "$tmp/db" ] || fail "deinstall kept data despite the removal marker"
[ ! -e "$tmp/run" ] || fail "deinstall kept the runtime dir"

[ ! -e "$tmp/persistent" ] || fail "RAM disk system kept marked results"
sbox
rm "$tmp/persistent/.remove-on-deinstall" "$tmp/db/.remove-on-deinstall"
(unset PKG_UPGRADE; sh "$tmp/sbox.sh") || fail "unmarked deinstall failed"
[ -d "$tmp/persistent" ] && [ -d "$tmp/db" ] || fail "unmarked results removed"

[ "$rc" -eq 0 ] && echo "ok pkg scripts"
exit "$rc"
