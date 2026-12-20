#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
binary=$1
enabled=$2
checker=$3

mkdir -p build_test
tmp=$(mktemp -d build_test/.help.XXXXXX)
trap 'rm -rf "$tmp"' 0

run_case() {
    kind=$1
    shift
    status=0
    "$binary" "$@" >"$tmp/out" 2>"$tmp/err" || status=$?
    "$checker" "$enabled" "$kind" "$status" "$tmp/out" "$tmp/err" || {
        printf '[ERROR] CLI black-box test failed: panthx %s\n' "$*" >&2
        exit 1
    }
}

run_case help help
run_case help -h
run_case help --help
run_case invalid --unknown
run_case invalid help extra
