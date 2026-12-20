#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

mkdir -p build_test
tmp=$(mktemp -d build_test/.config.XXXXXX)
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
[ "$(sh scripts/make.sh --get build_SystemCompiler)" = auto ] || fail 'Compiler selection must default to auto-detect.'
[ "$(sh scripts/make.sh --get build_Architecture)" = x86_64 ] || fail 'Architecture must default to x86_64.'
[ "$(sh scripts/make.sh --get build_ArmModel)" = armv7 ] || fail 'ARM model must default to armv7.'
[ "$(sh scripts/make.sh --get help_Help)" = y ] || fail 'Unexpected default help setting.'
[ "$(sh scripts/make.sh --get build_Compression)" = n ] || fail 'Compression must default to disabled.'
[ "$(sh scripts/make.sh --get build_CompressionLevel)" = 8 ] || fail 'Compression level must default to 8.'
[ "$(sh scripts/make.sh --get build_CompressionLzma)" = n ] || fail 'LZMA must default to disabled.'
[ "$(sh scripts/make.sh --get build_CompressionUltraBrute)" = n ] || fail 'Ultra-Brute must default to disabled.'
[ "$(sh scripts/make.sh --get build_GeneralStripMode)" = none ] || fail 'Symbols must be kept by default.'

check_build_config_error() {
    status=0
    sh scripts/build.sh --no-tests > "$tmp/build-config-error" 2>&1 || status=$?
    [ "$status" -ne 0 ] || fail "The build accepted $1."
    grep -F 'run scripts/make.sh to configure the build.' "$tmp/build-config-error" >/dev/null ||
        fail "The build did not explain how to configure $1."
}

mv config.mak "$tmp/valid-config.mak"
check_build_config_error 'a missing configuration'
mv "$tmp/valid-config.mak" config.mak

cp tests/config/fixtures/wrong-prefix.mak config.mak
check_build_config_error 'an invalid configuration'
sh scripts/make.sh --reset >/dev/null

test_compiler=$(command -v gcc || command -v cc || command -v sed)
status=0
printf '1\n1\n' | sh scripts/make.sh --console > "$tmp/system-menu" 2>&1 || status=$?
[ "$status" -ne 0 ] || fail 'Incomplete compiler-menu input should be rejected.'
manual_line=$(sed -n '/Enter compiler path/p' "$tmp/system-menu" | sed -n '1p')
manual_option=$(printf '%s\n' "$manual_line" | sed 's/^[[:space:]]*//' | cut -d ')' -f 1)
case $manual_option in
    ''|*[!0-9]*) fail 'Could not locate the compiler path option.' ;;
esac
{
    printf '1\n1\n%s\n%s\n5\n3\n' "$manual_option" "$test_compiler"
} | sh scripts/make.sh --console > "$tmp/compiler-selection"
[ "$(sh scripts/make.sh --get build_SystemCompiler)" = "$test_compiler" ] ||
    fail 'A repository-relative or absolute compiler path was not saved.'

check_architecture() {
    selection=$1
    expected=$2
    sh scripts/make.sh --reset >/dev/null
    printf '1\n2\n%s\n5\n3\n' "$selection" |
        sh scripts/make.sh --console > "$tmp/architecture-output"
    [ "$(sh scripts/make.sh --get build_Architecture)" = "$expected" ] ||
        fail "Build Architecture did not save $expected."
}

check_arm_model() {
    selection=$1
    expected=$2
    sh scripts/make.sh --reset >/dev/null
    printf '1\n2\n6\n3\n%s\n6\n3\n' "$selection" |
        sh scripts/make.sh --console > "$tmp/arm-model-output"
    [ "$(sh scripts/make.sh --get build_Architecture)" = arm ] ||
        fail 'ARM model selection did not retain the ARM architecture.'
    [ "$(sh scripts/make.sh --get build_ArmModel)" = "$expected" ] ||
        fail "ARM model did not save $expected."
}

check_architecture 2 i386
check_architecture 3 i486
check_architecture 4 i586
check_architecture 5 i686
check_arm_model 1 armv7
check_arm_model 2 aarch64
check_arm_model 3 armsf
check_arm_model 4 armhf

sh scripts/make.sh --reset >/dev/null
sh scripts/make.sh --console \
    < tests/config/fixtures/console-selections.txt > "$tmp/console-output"
[ "$(sh scripts/make.sh --get build_Architecture)" = arm ] || fail 'General submenu did not save the ARM architecture.'
[ "$(sh scripts/make.sh --get build_ArmModel)" = aarch64 ] || fail 'ARM model submenu did not save aarch64.'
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
    grep -F 'Build System: auto' >/dev/null || fail 'Build System is missing from the General submenu.'
sed -n '/^General Configuration$/,/^Select an option:/p' "$tmp/console-output" |
    grep -F 'Build Architecture: arm' >/dev/null || fail 'Build Architecture is missing from the General submenu.'
sed -n '/^General Configuration$/,/^Select an option:/p' "$tmp/console-output" |
    grep -F 'ARM model: armv7' >/dev/null || fail 'ARM model is missing from the General submenu.'
sed -n '/^General Configuration$/,/^Select an option:/p' "$tmp/console-output" |
    grep -F 'Command help: n' >/dev/null || fail 'Command help is missing from the General submenu.'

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
