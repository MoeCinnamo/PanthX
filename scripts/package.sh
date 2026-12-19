#!/bin/sh
set -eu

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

[ "$#" -eq 7 ] || fail 'Usage: scripts/package.sh INPUT OUTPUT STRIP_MODE COMPRESS LEVEL LZMA ULTRA_BRUTE'
input=$1
output=$2
strip_mode=$3
compress=$4
level=$5
lzma=$6
ultra_brute=$7

[ -f "$input" ] || fail "Input executable not found: $input"
case $strip_mode in
    none|debug|all) ;;
    *) fail "Invalid symbol handling mode: $strip_mode" ;;
esac
case $compress:$level:$lzma:$ultra_brute in
    y:[1-9]:y:y|y:[1-9]:y:n|y:[1-9]:n:y|y:[1-9]:n:n|n:[1-9]:y:y|n:[1-9]:y:n|n:[1-9]:n:y|n:[1-9]:n:n) ;;
    *) fail 'Invalid compression settings.' ;;
esac

cp "$input" "$output" || fail 'Could not prepare the candidate executable.'
if [ "$strip_mode" != none ]; then
    strip_program=${STRIP:-strip}
    command -v "$strip_program" >/dev/null 2>&1 ||
        fail "Strip tool not found: $strip_program"
    case $strip_mode in
        debug) "$strip_program" --strip-debug "$output" ;;
        all) "$strip_program" --strip-all "$output" ;;
    esac || fail 'Could not strip symbols from the candidate executable.'
fi

if [ "$compress" = y ]; then
    upx_program=${UPX:-upx}
    command -v "$upx_program" >/dev/null 2>&1 ||
        fail "UPX compression is enabled but UPX was not found: $upx_program"
    compressed=$output.upx
    trap 'rm -f "$compressed"' 0
    if [ "$ultra_brute" = y ]; then
        set -- --ultra-brute
    else
        set -- "-$level"
    fi
    if [ "$lzma" = y ]; then set -- "$@" --lzma; else set -- "$@" --no-lzma; fi
    "$upx_program" --no-env "$@" -o "$compressed" "$output" ||
        fail 'UPX compression failed; the candidate was not published.'
    "$upx_program" -t "$compressed" ||
        fail 'UPX integrity check failed; the candidate was not published.'
    mv -f "$compressed" "$output" ||
        fail 'Could not finalize the compressed candidate.'
    trap - 0
fi
