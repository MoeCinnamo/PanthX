#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

[ -d pkg/llhttp/node_modules ] ||
    fail 'Install the locked llhttp generator dependencies with npm ci --ignore-scripts in pkg/llhttp.'

npm --prefix pkg/llhttp run build
printf '[INFO] Generated llhttp sources in the pinned submodule build directory.\n'
