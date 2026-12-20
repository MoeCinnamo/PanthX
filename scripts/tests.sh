#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

if [ "$#" -ne 7 ]; then
    printf '[ERROR] Usage: scripts/tests.sh SERVER HELP WHITE_BOX_HELP CLI_TEST CONFIG_TEST HTTP_UNIT HTTP_TEST\n' >&2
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
"$5"
printf '[INFO] JSON configuration tests passed.\n'
"$6"
printf '[INFO] HTTP parser tests passed.\n'
sh scripts/tests/http_test.sh "$1" "$7"
printf '[INFO] HTTP black-box tests passed.\n'
