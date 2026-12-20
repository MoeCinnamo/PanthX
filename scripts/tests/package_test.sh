#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

mkdir -p build_test
tmp=$(mktemp -d build_test/.package.XXXXXX)
trap 'rm -rf "$tmp"' 0
cp tests/package/fixtures/input.txt "$tmp/input"
printf '%s\n' \
    '#!/bin/sh' \
    'set -eu' \
    'printf "%s\n" "$@" >> "$UPX_LOG"' \
    'output=' \
    'input=' \
    'while [ "$#" -gt 0 ]; do' \
    '    case $1 in' \
    '        -o) output=$2; shift 2 ;;' \
    '        -t) exit 0 ;;' \
    '        -*) shift ;;' \
    '        *) input=$1; shift ;;' \
    '    esac' \
    'done' \
    '[ -n "$output" ] && [ -n "$input" ]' \
    'cp "$input" "$output"' > "$tmp/fake-upx"
chmod +x "$tmp/fake-upx"

: > "$tmp/upx.log"
UPX="$tmp/fake-upx" UPX_LOG="$tmp/upx.log" \
    sh scripts/package.sh "$tmp/input" "$tmp/regular" none y 6 y n
grep -F -x -e '--no-env' "$tmp/upx.log" >/dev/null ||
    fail 'UPX environment options were not disabled.'
grep -F -x -e '-6' "$tmp/upx.log" >/dev/null ||
    fail 'The selected compression level was not passed to UPX.'
grep -F -x -e '--lzma' "$tmp/upx.log" >/dev/null ||
    fail 'The LZMA option was not passed to UPX.'

if UPX="$tmp/missing-upx" \
    sh scripts/package.sh "$tmp/input" "$tmp/missing" none y 8 n n >/dev/null 2>&1; then
    fail 'The build accepted enabled compression without UPX.'
fi

: > "$tmp/upx.log"
UPX="$tmp/fake-upx" UPX_LOG="$tmp/upx.log" \
    sh scripts/package.sh "$tmp/input" "$tmp/ultra" none y 2 n y
grep -F -x -e '--ultra-brute' "$tmp/upx.log" >/dev/null ||
    fail 'Ultra-Brute was not passed to UPX.'
if grep -F -x -e '-2' "$tmp/upx.log" >/dev/null; then
    fail 'The normal compression level must not be passed in Ultra-Brute mode.'
fi
grep -F -x -e '--no-lzma' "$tmp/upx.log" >/dev/null ||
    fail 'The disabled LZMA setting was not passed explicitly to UPX.'

printf '%s\n' \
    '#!/bin/sh' \
    'set -eu' \
    'printf "%s\n" "$@" >> "$STRIP_LOG"' > "$tmp/fake-strip"
chmod +x "$tmp/fake-strip"
: > "$tmp/strip.log"
STRIP="$tmp/fake-strip" STRIP_LOG="$tmp/strip.log" \
    sh scripts/package.sh "$tmp/input" "$tmp/debug" debug n 8 n n
grep -F -x -e '--strip-debug' "$tmp/strip.log" >/dev/null ||
    fail 'Debug-only symbol stripping was not selected.'
: > "$tmp/strip.log"
STRIP="$tmp/fake-strip" STRIP_LOG="$tmp/strip.log" \
    sh scripts/package.sh "$tmp/input" "$tmp/all" all n 8 n n
grep -F -x -e '--strip-all' "$tmp/strip.log" >/dev/null ||
    fail 'Full symbol stripping was not selected.'
