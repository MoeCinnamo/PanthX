#!/bin/sh
set -eu
binary=$1
enabled=$2

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

[ -x "$binary" ] || fail "Missing executable: $binary"
expected='PanthX - High-performance web server

Usage:
  panthx [command] [options]

Commands:
  help          Show available commands and options

Options:
  -h, --help    Show this help message'

check_help() {
    status=0
    output=$("$binary" "$@" 2>&1) || status=$?
    if [ "$enabled" = y ]; then
        [ "$status" -eq 0 ] || fail "Help failed: panthx $*"
        # Normalize Windows CRLF output before comparing.
        output=$(printf '%s' "$output" | tr -d '\r')
        [ "$output" = "$expected" ] || fail "Unexpected help: panthx $*"
    else
        [ "$status" -ne 0 ] && [ -z "$output" ] || fail "Help not disabled: panthx $*"
    fi
}

check_help
check_help help
check_help -h
check_help --help
if "$binary" --unknown >/dev/null 2>&1; then
    fail 'Unknown option accepted.'
fi
if "$binary" help extra >/dev/null 2>&1; then
    fail 'Extra argument accepted.'
fi
