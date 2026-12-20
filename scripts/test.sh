#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

if [ "$#" -eq 0 ]; then
    exec sh scripts/build.sh
fi
if [ "$#" -eq 1 ] && [ "$1" = --coverage ]; then
    exec sh scripts/build.sh --coverage
fi
printf '[ERROR] Usage: scripts/test.sh [--coverage]\n' >&2
exit 1
