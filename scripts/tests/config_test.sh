#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

tmp=$(mktemp -d)
had_config=n
if [ -f config.mak ]; then
    cp config.mak "$tmp/config.mak"
    had_config=y
fi
restore_config() {
    if [ "$had_config" = y ]; then
        mv -f "$tmp/config.mak" config.mak
    else
        rm -f config.mak
    fi
    rm -rf "$tmp"
}
trap restore_config 0

sh scripts/make.sh --reset >/dev/null
[ "$(sh scripts/make.sh --get help_Help)" = y ] || fail 'Unexpected default help setting.'
[ "$(sh scripts/make.sh --get build_Compression)" = n ] || fail 'Compression must default to disabled.'
[ "$(sh scripts/make.sh --get build_CompressionLevel)" = 8 ] || fail 'Compression level must default to 8.'
[ "$(sh scripts/make.sh --get build_CompressionLzma)" = n ] || fail 'LZMA must default to disabled.'
[ "$(sh scripts/make.sh --get build_CompressionUltraBrute)" = n ] || fail 'Ultra-Brute must default to disabled.'
[ "$(sh scripts/make.sh --get build_GeneralStripMode)" = none ] || fail 'Symbols must be kept by default.'

sh scripts/make.sh --console \
    < tests/config/fixtures/console-selections.txt > "$tmp/console-output"
[ "$(sh scripts/make.sh --get help_Help)" = n ] || fail 'General submenu did not save the help setting.'
[ "$(sh scripts/make.sh --get build_Compression)" = y ] || fail 'Compression submenu did not save UPX.'
[ "$(sh scripts/make.sh --get build_CompressionLevel)" = 4 ] || fail 'Compression submenu did not save the level.'
[ "$(sh scripts/make.sh --get build_CompressionLzma)" = y ] || fail 'Compression submenu did not save LZMA.'
[ "$(sh scripts/make.sh --get build_CompressionUltraBrute)" = y ] || fail 'Compression submenu did not save Ultra-Brute.'
[ "$(sh scripts/make.sh --get build_GeneralStripMode)" = debug ] || fail 'General submenu did not save symbol handling.'
if sed -n '/^PanthX Build Configuration$/,/^Select an option:/p' "$tmp/console-output" |
    grep -F 'Command help:' >/dev/null; then
    fail 'Command help is still in the main menu.'
fi
sed -n '/^General Configuration$/,/^Select an option:/p' "$tmp/console-output" |
    grep -F 'Command help:' >/dev/null || fail 'Command help is missing from the General submenu.'

cp tests/config/fixtures/duplicate-config.mak config.mak
if sh scripts/make.sh --get help_Help >/dev/null 2>&1; then
    fail 'Duplicate configuration keys were accepted.'
fi

cp tests/config/fixtures/wrong-prefix.mak config.mak
if sh scripts/make.sh --get help_Help >/dev/null 2>&1; then
    fail 'A configuration key with the wrong package prefix was accepted.'
fi

sed "s|@MARKER@|$tmp/marker|g" \
    tests/config/fixtures/command-substitution.mak.in > config.mak
if sh scripts/make.sh --get help_Help >/dev/null 2>&1; then
    fail 'Unknown configuration keys were accepted.'
fi
[ ! -e "$tmp/marker" ] || fail 'Configuration content was executed as shell code.'
