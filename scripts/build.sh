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

help=$(sh scripts/make.sh --get app_Help)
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
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
printf '[INFO] Compiler: %s, jobs: %s, app_Help=%s\n' "$cc" "$jobs" "$help"

# 按批次等待每个编译进程, 避免某个目标失败时仍然继续链接.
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
    compile cmd/panthx/main.c main -DAPP_HELP
    compile internal/app/help.c help
    set -- "$@" "$work/help.o"
    if [ "$tests" = y ]; then
        compile internal/app/tests/help_test.c help_test
    fi
else
    compile cmd/panthx/main.c main
fi
wait_batch

# 测试只接触候选文件. 失败时保留上次成功构建的产物.
binary=panthx$suffix
"$cc" "$@" -o "$work/$binary"
if [ "$tests" = y ]; then
    if [ "$help" = y ]; then
        "$cc" "$work/help_test.o" "$work/help.o" -o "$work/help_test$suffix"
    fi
    sh scripts/tests.sh "$work/$binary" "$help" "$work/help_test$suffix"
else
    printf '[WARN] Tests skipped (--no-tests).\n' >&2
fi
mv -f "$work/$binary" "build/$binary"
printf '[INFO] Built build/%s\n' "$binary"
