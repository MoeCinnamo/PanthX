#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
repo_root=$(pwd)

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

jobs=$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || printf 1)
tests=y
coverage=n
kind=elf
while [ "$#" -gt 0 ]; do
    case $1 in
        -j)
            [ "$#" -ge 2 ] || fail 'Missing job count after -j.'
            jobs=$2
            shift
            ;;
        --no-tests) tests=n ;;
        --coverage) coverage=y ;;
        --kind)
            [ "$#" -ge 2 ] || fail 'Missing output kind after --kind.'
            kind=$2
            shift
            ;;
        --shared) kind=shared ;;
        --static) kind=static ;;
        --help|-h)
            printf '%s\n' \
                'Usage: scripts/build.sh [-j N] [--no-tests] [--coverage]' \
                '       [--kind elf|shared|static] [--shared|--static]'
            exit 0
            ;;
        *) fail "Unknown option: $1" ;;
    esac
    shift
done
case $jobs in
    ''|*[!0-9]*) fail 'Job count must be a positive integer.' ;;
esac
[ "$jobs" -gt 0 ] 2>/dev/null || fail 'Job count must be a positive integer.'
case $kind in
    elf|shared|static) ;;
    *) fail "Unknown output kind: $kind" ;;
esac
[ "$coverage" = n ] || [ "$tests" = y ] ||
    fail 'Coverage requires tests; remove --no-tests.'

if [ ! -f config.mak ] ||
    ! sh scripts/make.sh --get build_SystemCompiler >/dev/null 2>&1; then
    fail 'Missing or invalid config.mak; run scripts/make.sh to configure the build.'
fi

case $(uname -s) in
    Linux) ;;
    *) fail 'This build phase supports Linux only; macOS and Windows are deferred.' ;;
esac

compiler_setting=$(sh scripts/make.sh --get build_SystemCompiler)
architecture=$(sh scripts/make.sh --get build_Architecture)
arm_model=$(sh scripts/make.sh --get build_ArmModel)
help=$(sh scripts/make.sh --get help_Help)
compression=$(sh scripts/make.sh --get build_Compression)
compression_level=$(sh scripts/make.sh --get build_CompressionLevel)
compression_lzma=$(sh scripts/make.sh --get build_CompressionLzma)
compression_ultra_brute=$(sh scripts/make.sh --get build_CompressionUltraBrute)
strip_mode=$(sh scripts/make.sh --get build_GeneralStripMode)

target_flags=
context_arch=
context_float_flag=
case $architecture in
    x86_64)
        target_flags='-m64 -march=x86-64'
        context_arch=x86
        ;;
    i386|i486|i586|i686)
        target_flags="-m32 -march=$architecture"
        context_arch=x86
        ;;
    arm)
        case $arm_model in
            armv7)
                target_flags='-march=armv7-a'
                context_arch=arm
                ;;
            aarch64)
                target_flags='-march=armv8-a'
                context_arch=aarch64
                ;;
            armsf)
                target_flags='-march=armv7-a -mfloat-abi=soft'
                context_arch=arm
                context_float_flag=-DFORCE_SOFT_FLOAT
                ;;
            armhf)
                target_flags='-march=armv7-a -mfloat-abi=hard -mfpu=vfpv3-d16'
                context_arch=arm
                context_float_flag=-DFORCE_HARD_FLOAT
                ;;
            *) fail "Unsupported ARM model: $arm_model" ;;
        esac
        ;;
    *) fail "Unsupported architecture: $architecture" ;;
esac

resolve_compiler() {
    selected=$1
    if [ -n "${CC:-}" ]; then
        selected=$CC
    fi
    if [ "$selected" = auto ]; then
        case $architecture:$arm_model in
            x86_64:*) candidates='x86_64-linux-musl-gcc musl-gcc gcc cc' ;;
            i386:*|i486:*|i586:*|i686:*)
                candidates='i686-linux-musl-gcc i686-linux-gnu-gcc musl-gcc gcc cc'
                ;;
            arm:aarch64)
                candidates='aarch64-linux-musl-gcc aarch64-linux-gnu-gcc'
                ;;
            arm:armsf)
                candidates='arm-linux-musleabi-gcc arm-linux-gnueabi-gcc'
                ;;
            arm:armhf)
                candidates='arm-linux-musleabihf-gcc arm-linux-gnueabihf-gcc'
                ;;
            arm:armv7)
                candidates='arm-linux-musleabihf-gcc arm-linux-musleabi-gcc arm-linux-gnueabihf-gcc arm-linux-gnueabi-gcc'
                ;;
        esac
        for candidate in $candidates; do
            if command -v "$candidate" >/dev/null 2>&1; then
                cc=$candidate
                return
            fi
        done
        fail "No compiler found for $architecture/$arm_model; select one in scripts/make.sh."
    fi
    case $selected in
        */*)
            case $selected in
                /*) cc=$selected ;;
                *) cc="$repo_root/$selected" ;;
            esac
            [ -f "$cc" ] && [ -x "$cc" ] ||
                fail "Compiler is not an executable file: $selected"
            ;;
        *)
            command -v "$selected" >/dev/null 2>&1 ||
                fail "Compiler not found: $selected"
            cc=$selected
            ;;
    esac
}
resolve_compiler "$compiler_setting"
if [ "$kind" != elf ] && [ "$compression" = y ]; then
    fail 'UPX compression is only supported for executable output.'
fi
if [ "$kind" = static ] && [ "$strip_mode" = all ]; then
    fail 'Static libraries must retain linker symbols; select debug-only stripping or no stripping.'
fi

if [ ! -f pkg/llhttp/build/llhttp.h ] || [ ! -f pkg/llhttp/build/c/llhttp.c ]; then
    if [ ! -d pkg/llhttp/node_modules ]; then
        fail 'Run npm ci --ignore-scripts in pkg/llhttp before the first build.'
    fi
    sh scripts/generate-llhttp.sh
fi

mkdir -p build build_test
work=$(mktemp -d build_test/.panthx.XXXXXX)
trap 'rm -rf "$work"' 0
trap 'exit 1' HUP INT TERM

printf '[INFO] Compiler: %s, architecture: %s/%s, output: %s, jobs: %s\n' \
    "$cc" "$architecture" "$arm_model" "$kind" "$jobs"

base_flags='-std=c11 -D_POSIX_C_SOURCE=200809L -Wall -Wextra -Wpedantic -O2 -fPIC -fvisibility=hidden'
include_flags='-Iinternal -Iinclude -Ipkg/yyjson/src -Ipkg/llhttp/build'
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
    object_file=$2
    shift 2
    (
        "$cc" $target_flags $base_flags ${coverage_flag-} $include_flags "$@" \
            -c "$source_file" -o "$work/$object_file.o"
    ) &
    pids="$pids $!"
    count=$((count + 1))
    if [ "$count" -ge "$jobs" ]; then
        wait_batch
    fi
}

compile_project() {
    project_source=$1
    project_object=$2
    shift 2
    compile "$project_source" "$project_object" -Werror "$@"
}

compile_asm() {
    source_file=$1
    object_file=$2
    shift 2
    (
        "$cc" $target_flags -Wall -Wextra -Wpedantic -O2 -fPIC \
            -fvisibility=hidden $include_flags "$@" \
            -c "$source_file" -o "$work/$object_file.o"
    ) &
    pids="$pids $!"
    count=$((count + 1))
    if [ "$count" -ge "$jobs" ]; then
        wait_batch
    fi
}

coverage_flag=
if [ "$coverage" = y ]; then coverage_flag=--coverage; fi

compile_project internal/api/api.c api
compile_project internal/config/config.c config
compile_project internal/http/http.c http
compile_project internal/server/connection.c connection
compile_project internal/server/listener.c listener
compile_project internal/server/server.c server
compile_project internal/platform/linux/event.c event
compile_project internal/platform/linux/socket.c socket
if [ "$context_arch" = x86 ]; then
    coroutine_source=internal/runtime/coroutine_libaco.c
    compile_project internal/runtime/coroutine_libaco.c coroutine -Ipkg/libaco
    compile pkg/libaco/aco.c aco -Ipkg/libaco
    compile_asm pkg/libaco/acosw.S acosw -Ipkg/libaco
else
    coroutine_source=internal/runtime/coroutine_libucontext.c
    compile_project internal/runtime/coroutine_libucontext.c coroutine \
        -Ipkg/libucontext/include \
        -Ipkg/libucontext/arch/$context_arch/include \
        -Ipkg/libucontext/arch/common/include \
        -Ipkg/libucontext/arch/$context_arch \
        -Ipkg/libucontext/arch/common
    compile_asm pkg/libucontext/arch/$context_arch/getcontext.S libucontext_getcontext \
        $context_float_flag \
        -Ipkg/libucontext/include \
        -Ipkg/libucontext/arch/$context_arch/include \
        -Ipkg/libucontext/arch/common/include \
        -Ipkg/libucontext/arch/$context_arch \
        -Ipkg/libucontext/arch/common
    compile_asm pkg/libucontext/arch/$context_arch/setcontext.S libucontext_setcontext \
        $context_float_flag \
        -Ipkg/libucontext/include \
        -Ipkg/libucontext/arch/$context_arch/include \
        -Ipkg/libucontext/arch/common/include \
        -Ipkg/libucontext/arch/$context_arch \
        -Ipkg/libucontext/arch/common
    compile_asm pkg/libucontext/arch/$context_arch/swapcontext.S libucontext_swapcontext \
        $context_float_flag \
        -Ipkg/libucontext/include \
        -Ipkg/libucontext/arch/$context_arch/include \
        -Ipkg/libucontext/arch/common/include \
        -Ipkg/libucontext/arch/$context_arch \
        -Ipkg/libucontext/arch/common
    compile pkg/libucontext/arch/$context_arch/makecontext.c libucontext_makecontext \
        -Ipkg/libucontext/include \
        -Ipkg/libucontext/arch/$context_arch/include \
        -Ipkg/libucontext/arch/common/include \
        -Ipkg/libucontext/arch/$context_arch \
        -Ipkg/libucontext/arch/common
    compile pkg/libucontext/arch/$context_arch/trampoline.c libucontext_trampoline \
        -Ipkg/libucontext/include \
        -Ipkg/libucontext/arch/$context_arch/include \
        -Ipkg/libucontext/arch/common/include \
        -Ipkg/libucontext/arch/$context_arch \
        -Ipkg/libucontext/arch/common
fi
# Keep the upstream warning exception scoped to llhttp translation units.
compile pkg/llhttp/src/native/api.c llhttp_api -Wno-unused-parameter
compile pkg/llhttp/src/native/http.c llhttp_http -Wno-unused-parameter
compile pkg/llhttp/build/c/llhttp.c llhttp -Wno-unused-parameter
compile pkg/yyjson/src/yyjson.c yyjson

build_test_server=n
if [ "$kind" = elf ] || [ "$tests" = y ]; then
    build_test_server=y
    if [ "$help" = y ]; then
        compile_project cmd/panthx/main.c main -DPANTHX_HELP_ENABLED
        compile_project internal/app/app.c app -DPANTHX_HELP_ENABLED
        compile_project internal/help/help.c help
    else
        compile_project cmd/panthx/main.c main
        compile_project internal/app/app.c app
    fi
fi
if [ "$tests" = y ]; then
    if [ "$help" = y ]; then
        compile_project internal/help/tests/help_test.c help_unit
    fi
    compile_project tests/help/help_test.c cli_test
    compile_project internal/config/tests/config_test.c config_test
    compile_project internal/http/tests/http_test.c http_test
    compile_project tests/http/http_test.c http_blackbox_test
fi
wait_batch

link_objects() {
    output=$1
    shift
    if [ "$context_arch" = x86 ]; then
        "$cc" $target_flags ${coverage_flag-} "$@" \
            "$work/api.o" "$work/config.o" "$work/http.o" \
            "$work/connection.o" "$work/listener.o" "$work/server.o" \
            "$work/event.o" "$work/socket.o" "$work/coroutine.o" \
            "$work/aco.o" "$work/acosw.o" "$work/llhttp_api.o" \
            "$work/llhttp_http.o" "$work/llhttp.o" "$work/yyjson.o" \
            -o "$output"
    else
        "$cc" $target_flags ${coverage_flag-} "$@" \
            "$work/api.o" "$work/config.o" "$work/http.o" \
            "$work/connection.o" "$work/listener.o" "$work/server.o" \
            "$work/event.o" "$work/socket.o" "$work/coroutine.o" \
            "$work/libucontext_getcontext.o" "$work/libucontext_setcontext.o" \
            "$work/libucontext_swapcontext.o" "$work/libucontext_makecontext.o" \
            "$work/libucontext_trampoline.o" "$work/llhttp_api.o" \
            "$work/llhttp_http.o" "$work/llhttp.o" "$work/yyjson.o" \
            -o "$output"
    fi
}

candidate_server=$work/panthx-test.elf
if [ "$build_test_server" = y ]; then
    if [ "$help" = y ]; then
        link_objects "$candidate_server" "$work/main.o" "$work/app.o" "$work/help.o"
    else
        link_objects "$candidate_server" "$work/main.o" "$work/app.o"
    fi
    sh scripts/package.sh "$candidate_server" "$work/panthx-test-packaged.elf" \
        "$strip_mode" "$compression" "$compression_level" \
        "$compression_lzma" "$compression_ultra_brute"
    candidate_server=$work/panthx-test-packaged.elf
fi

if [ "$tests" = y ]; then
    if [ "$help" = y ]; then
        "$cc" $target_flags ${coverage_flag-} "$work/help_unit.o" "$work/help.o" \
            -o "$work/help-unit"
    fi
    "$cc" $target_flags ${coverage_flag-} "$work/cli_test.o" -o "$work/cli-test"
    "$cc" $target_flags ${coverage_flag-} "$work/config_test.o" \
        "$work/config.o" "$work/yyjson.o" -o "$work/config-test"
    "$cc" $target_flags ${coverage_flag-} "$work/http_test.o" \
        "$work/http.o" "$work/llhttp_api.o" "$work/llhttp_http.o" \
        "$work/llhttp.o" -o "$work/http-unit"
    "$cc" $target_flags ${coverage_flag-} "$work/http_blackbox_test.o" \
        -o "$work/http-blackbox-test"
    sh scripts/tests.sh "$candidate_server" "$help" "$work/help-unit" \
        "$work/cli-test" "$work/config-test" "$work/http-unit" \
        "$work/http-blackbox-test"
else
    printf '[WARN] Tests skipped (--no-tests).\n' >&2
fi

case $kind in
    elf)
        artifact=$work/panthx.elf
        cp "$candidate_server" "$artifact"
        destination=build/panthx.elf
        ;;
    shared)
        link_objects "$work/libpanthx.so" -shared -Wl,-soname,libpanthx.so.1
        sh scripts/package.sh "$work/libpanthx.so" "$work/libpanthx-final.so" \
            "$strip_mode" n "$compression_level" n n
        artifact=$work/libpanthx-final.so
        destination=build/libpanthx.so
        ;;
    static)
        ar_program=${AR:-ar}
        command -v "$ar_program" >/dev/null 2>&1 || fail "Archiver not found: $ar_program"
        if [ "$context_arch" = x86 ]; then
            "$ar_program" rcs "$work/libpanthx.a" \
                "$work/api.o" "$work/config.o" "$work/http.o" \
                "$work/connection.o" "$work/listener.o" "$work/server.o" \
                "$work/event.o" "$work/socket.o" "$work/coroutine.o" \
                "$work/aco.o" "$work/acosw.o" "$work/llhttp_api.o" \
                "$work/llhttp_http.o" "$work/llhttp.o" "$work/yyjson.o"
        else
            "$ar_program" rcs "$work/libpanthx.a" \
                "$work/api.o" "$work/config.o" "$work/http.o" \
                "$work/connection.o" "$work/listener.o" "$work/server.o" \
                "$work/event.o" "$work/socket.o" "$work/coroutine.o" \
                "$work/libucontext_getcontext.o" "$work/libucontext_setcontext.o" \
                "$work/libucontext_swapcontext.o" "$work/libucontext_makecontext.o" \
                "$work/libucontext_trampoline.o" "$work/llhttp_api.o" \
                "$work/llhttp_http.o" "$work/llhttp.o" "$work/yyjson.o"
        fi
        sh scripts/package.sh "$work/libpanthx.a" "$work/libpanthx-final.a" \
            "$strip_mode" n "$compression_level" n n
        artifact=$work/libpanthx-final.a
        destination=build/libpanthx.a
        ;;
esac

if [ "$coverage" = y ]; then
    gcov_program=${GCOV:-gcov}
    command -v "$gcov_program" >/dev/null 2>&1 ||
        fail "Coverage is enabled but gcov was not found: $gcov_program"
    report=build_test/coverage/run.$$
    mkdir -p "$report"
    (
        cd "$report"
        gcov_one() {
            object_file=$1
            source_file=$2
            object_path="$repo_root/$work/$object_file.o"
            if [ -f "$object_path" ]; then
                "$gcov_program" -o "$object_path" "$repo_root/$source_file"
            fi
        }
        gcov_one api internal/api/api.c
        gcov_one config internal/config/config.c
        gcov_one http internal/http/http.c
        gcov_one connection internal/server/connection.c
        gcov_one listener internal/server/listener.c
        gcov_one server internal/server/server.c
        gcov_one event internal/platform/linux/event.c
        gcov_one socket internal/platform/linux/socket.c
        gcov_one coroutine "$coroutine_source"
        if [ "$context_arch" = x86 ]; then
            gcov_one aco pkg/libaco/aco.c
        else
            gcov_one libucontext_makecontext pkg/libucontext/arch/$context_arch/makecontext.c
            gcov_one libucontext_trampoline pkg/libucontext/arch/$context_arch/trampoline.c
        fi
        gcov_one main cmd/panthx/main.c
        gcov_one app internal/app/app.c
        gcov_one help internal/help/help.c
        gcov_one help_unit internal/help/tests/help_test.c
        gcov_one cli_test tests/help/help_test.c
        gcov_one config_test internal/config/tests/config_test.c
        gcov_one http_test internal/http/tests/http_test.c
        gcov_one http_blackbox_test tests/http/http_test.c
        gcov_one llhttp_api pkg/llhttp/src/native/api.c
        gcov_one llhttp_http pkg/llhttp/src/native/http.c
        gcov_one llhttp pkg/llhttp/build/c/llhttp.c
        gcov_one yyjson pkg/yyjson/src/yyjson.c
        set -- ./*.gcov
        [ -f "$1" ] || fail 'Coverage report generation produced no files.'
    )
    printf '[INFO] Coverage report: %s\n' "$report"
fi

mv -f "$artifact" "$destination"
printf '[INFO] Built %s\n' "$destination"
