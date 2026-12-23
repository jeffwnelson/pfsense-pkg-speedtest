#!/bin/sh
# Test package registration and installed files in a disposable FreeBSD root.
# pfSense hooks are covered by tests/pkg_scripts.test.sh, not run on stock BSD.
set -eu
version=$1
name=pfSense-pkg-speedtest
archive="$PWD/dist/$name-$version.pkg"
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/var/db/pkg" "$root/var/cache/pkg" "$root/tmp"
pkg-static query -F "$archive" '%n-%v %q'
test "$(pkg-static query -F "$archive" '%n-%v')" = "$name-$version"
test_pkg() {
    pkg-static -r "$root" -o ABI=FreeBSD:16:amd64 "$@"
}
test_pkg add -I "$archive"
test "$(test_pkg query '%v' "$name")" = "$version"
while IFS= read -r file; do
    cmp "stage$file" "$root$file"
done <plist
test -x "$root/usr/local/bin/pfsense-speedtest"
test_pkg delete -Dy "$name"
while IFS= read -r file; do
    test ! -e "$root$file"
done <plist
