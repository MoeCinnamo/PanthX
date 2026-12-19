#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

jobs=$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || printf 1)
tests=y
while [ "$#" -gt 0 ]; do
    case $1 in
        -j)
            [ "$#" -ge 2 ] || fail 'Missing job count after -j.'
            jobs=$2
            shift
            ;;
        --no-tests) tests=n ;;
        --help|-h) printf 'Usage: scripts/build.sh [-j N] [--no-tests]\n'; exit 0 ;;
        *) fail "Unknown option: $1" ;;
    esac
    shift
done
case $jobs in
    ''|*[!0-9]*) fail 'Job count must be a positive integer.' ;;
esac
[ "$jobs" -gt 0 ] 2>/dev/null || fail 'Job count must be a positive integer.'

help=$(sh scripts/make.sh --get help_Help)
compression=$(sh scripts/make.sh --get build_Compression)
compression_level=$(sh scripts/make.sh --get build_CompressionLevel)
compression_lzma=$(sh scripts/make.sh --get build_CompressionLzma)
compression_ultra_brute=$(sh scripts/make.sh --get build_CompressionUltraBrute)
strip_mode=$(sh scripts/make.sh --get build_GeneralStripMode)
suffix=
case $(uname -s) in
    MSYS*|MINGW*|UCRT*|CLANG*)
        suffix=.exe
        cc=${CC:-gcc}
        ;;
    *)
        cc=${CC:-cc}
        if [ -z "${CC:-}" ] && command -v musl-gcc >/dev/null 2>&1; then
            cc=musl-gcc
        fi
        ;;
esac
command -v "$cc" >/dev/null 2>&1 || fail "Compiler not found: $cc"
mkdir -p build
work=$(mktemp -d build/.panthx.XXXXXX)
trap 'rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM
printf '[INFO] Compiler: %s, jobs: %s, help_Help=%s, compression=%s, strip=%s\n' \
    "$cc" "$jobs" "$help" "$compression" "$strip_mode"

# Wait for each compilation batch before linking.
pids=
count=0
wait_batch() {
    failed=0
    for pid in $pids; do
        wait "$pid" || failed=1
    done
    [ "$failed" = 0 ] || fail 'Compilation failed.'
    pids=
    count=0
}

compile() {
    source_file=$1
    object=$2
    shift 2
    "$cc" -std=c11 -D_POSIX_C_SOURCE=200809L -Wall -Wextra -Wpedantic \
        -O2 -Iinternal "$@" -c "$source_file" -o "$work/$object.o" &
    pids="$pids $!"
    count=$((count + 1))
    if [ "$count" -ge "$jobs" ]; then
        wait_batch
    fi
}

set -- "$work/main.o"
if [ "$help" = y ]; then
    compile cmd/panthx/main.c main -DPANTHX_HELP_ENABLED
    compile internal/help/help.c help
    set -- "$@" "$work/help.o"
    if [ "$tests" = y ]; then
        compile internal/help/tests/help_test.c help_test
    fi
else
    compile cmd/panthx/main.c main
fi
if [ "$tests" = y ]; then
    compile tests/help/help_test.c cli_test
fi
wait_batch

# Package and test only the candidate, preserving the last successful build on failure.
binary=panthx$suffix
"$cc" "$@" -o "$work/linked$binary"
sh scripts/package.sh "$work/linked$binary" "$work/$binary" "$strip_mode" \
    "$compression" "$compression_level" "$compression_lzma" "$compression_ultra_brute"
if [ "$tests" = y ]; then
    if [ "$help" = y ]; then
        "$cc" "$work/help_test.o" "$work/help.o" -o "$work/help_test$suffix"
    fi
    "$cc" "$work/cli_test.o" -o "$work/cli_test$suffix"
    sh scripts/tests.sh "$work/$binary" "$help" "$work/help_test$suffix" "$work/cli_test$suffix"
else
    printf '[WARN] Tests skipped (--no-tests).\n' >&2
fi
mv -f "$work/$binary" "build/$binary"
printf '[INFO] Built build/%s\n' "$binary"
