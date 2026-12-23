#!/bin/bash
# Run on the Linux Actions runner. Verify the tools before executing them.
set -euo pipefail
tools=$(mktemp -d)
trap 'rm -rf "$tools"' EXIT
download() {
    curl --fail --silent --show-error --location --retry 3 -o "$tools/$1" "https://github.com/$2"
    echo "$3  $tools/$1" | sha256sum --check
}
download actionlint.tgz rhysd/actionlint/releases/download/v1.7.12/actionlint_1.7.12_linux_amd64.tar.gz \
    8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8
tar -xzf "$tools/actionlint.tgz" -C "$tools" actionlint
# actionlint 1.7.12 predates GitHub's queue: max syntax.
"$tools/actionlint" -ignore '^unexpected key "queue" for "concurrency" section'
shellcheck .github/ci/*.sh

download phpstan.phar phpstan/phpstan/releases/download/2.4.1/phpstan.phar \
    cffaef13a39181cf196706da6540a9a987430306716044860cb04677d5406690
download psalm.phar vimeo/psalm/releases/download/7.48.2/psalm.phar \
    cfd8b5921a3aa5e3e0120092bed9380d9a6317fa608e8fe6797285d1ec26a315
php -d include_path=.:tests/stubs/pfsense "$tools/phpstan.phar" analyse --no-progress
php -d include_path=.:tests/stubs/pfsense "$tools/psalm.phar" --taint-analysis --no-progress --threads=1
