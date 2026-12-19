#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

# When run directly, build the configured candidate instead of testing an old artifact.
if [ "$#" -eq 0 ]; then
    exec sh scripts/build.sh
fi
if [ "$#" -ne 4 ]; then
    printf '[ERROR] Usage: scripts/tests.sh\n' >&2
    exit 1
fi

if [ "$2" = y ]; then
    "$3" || { printf '[ERROR] Help white-box tests failed.\n' >&2; exit 1; }
    printf '[INFO] Help white-box tests passed.\n'
fi
sh scripts/tests/help_test.sh "$1" "$2" "$4"
printf '[INFO] CLI black-box tests passed.\n'
sh scripts/tests/package_test.sh
printf '[INFO] Packaging option tests passed.\n'
sh scripts/tests/config_test.sh
printf '[INFO] Build configuration tests passed.\n'
