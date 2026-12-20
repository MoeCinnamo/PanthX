#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."

if [ "$#" -ne 2 ]; then
    printf '[ERROR] Usage: scripts/tests/http_test.sh SERVER_BINARY TEST_BINARY\n' >&2
    exit 1
fi

"$2" "$1"
