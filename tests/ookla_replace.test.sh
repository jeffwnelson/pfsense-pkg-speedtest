#!/bin/sh
# Copyright 2026 Jeff Nelson
# Licensed under the Apache License, Version 2.0.
#
# A checksum-valid candidate that cannot run must leave the old CLI intact.
set -eu
base=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export SPEEDTEST_LIB="$base/files/usr/local/pkg/speedtest_lib.inc"
SPEEDTEST_PHP=$(command -v php)
export SPEEDTEST_PHP SPEEDTEST_SKIP_EXEC=0

printf '#!/bin/sh\necho original\n' >"$tmp/cli"
chmod 555 "$tmp/cli"
printf '#!/bin/sh\nexit 1\n' >"$tmp/speedtest"
(cd "$tmp" && tar -Pcf fake.pkg -s ',^speedtest$,/usr/local/bin/speedtest,' speedtest)
# shellcheck disable=SC2016
php -r '
	$d = $argv[1];
	echo json_encode(["builds" => [[
		"version" => "1.0", "freebsd_major" => 13, "url" => "file://$d/fake.pkg",
		"pkg_size" => filesize("$d/fake.pkg"), "pkg_sha256" => hash_file("sha256", "$d/fake.pkg"),
		"bin_sha256" => hash_file("sha256", "$d/speedtest"),
	]]]);
' "$tmp" >"$tmp/manifest.json"
rc=0
sh "$base/files/usr/local/libexec/speedtest/ookla-install.sh" "$tmp/manifest.json" 16 "$tmp/cli" || rc=$?
[ "$rc" = 4 ]
[ "$("$tmp/cli")" = original ]
[ -z "$(find "$tmp" -name '*.install.*')" ]
