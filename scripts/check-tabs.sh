#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

tab=$(printf '\t')
if git grep -nI "$tab" -- \
    '*.c' '*.h' '*.S' '*.s' '*.sh' '*.lua' '*.py' '*.js' '*.ts' \
    '*.go' '*.rs' '*.cc' '*.cpp' '*.hh' '*.hpp' '*.yml' '*.yaml' \
    ':!pkg/**'; then
    printf '[ERROR] Hard tabs are not allowed in project-owned code.\n' >&2
    exit 1
else
    status=$?
    if [ "$status" -ne 1 ]; then
        exit "$status"
    fi
fi

printf '[INFO] No hard tabs found in project-owned code.\n'
