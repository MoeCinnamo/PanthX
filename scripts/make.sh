#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

usage() {
    printf '%s\n' 'Usage: scripts/make.sh [--console [--enable|--disable app_Help]]'
}

load_config() {
    help=y
    [ -f config.mak ] || return 0
    help=
    cr=$(printf '\r')
    # 配置只作为数据读取, 不执行其中的 Shell 命令.
    while IFS= read -r line || [ -n "$line" ]; do
        case ${line%"$cr"} in
            ''|'#'*) continue ;;
            app_Help=y|app_Help=n)
                [ -z "$help" ] || fail 'Duplicate app_Help setting.'
                help=${line#*=}
                help=${help%"$cr"}
                ;;
            *) fail 'Invalid config.mak entry. Expected app_Help=y or app_Help=n.' ;;
        esac
    done < config.mak
    [ -n "$help" ] || fail 'Missing app_Help in config.mak.'
}

save_config() {
    tmp=$(mktemp config.mak.tmp.XXXXXX)
    trap 'rm -f "$tmp"' EXIT
    printf 'app_Help=%s\n' "$help" > "$tmp"
    mv -f "$tmp" config.mak
    trap - EXIT
    printf '[INFO] Saved config.mak (app_Help=%s).\n' "$help"
}

console() {
    while :; do
        printf 'Include command help (app_Help)? [y/n, default %s] ' "$help"
        IFS= read -r answer || fail 'No response. Configuration unchanged.'
        case $answer in
            y|Y|yes) help=y; break ;;
            n|N|no) help=n; break ;;
            '') break ;;
        esac
    done
}

draw() {
    printf '\033[H\033[2JPanthX Build Configuration\n\n  Application\n'
    mark=' '
    [ "$help" = n ] || mark='*'
    i=0
    for item in "[$mark] Help (app_Help)" 'Save' 'Reset' 'Exit without saving'; do
        [ "$i" -ne 1 ] || printf '\n'
        if [ "$i" = "$focus" ]; then
            printf '  > \033[7m %s \033[0m\n' "$item"
        else
            printf '     %s\n' "$item"
        fi
        i=$((i + 1))
    done
    printf '\n  Arrows: move   Space/Enter: select   q: cancel\n'
}

read_key() {
    dd bs=1 count=1 2>/dev/null
}

tui() {
    [ -t 0 ] && [ -t 1 ] || fail 'A terminal is required. Use --console instead.'
    saved=$(stty -g)
    trap 'stty "$saved"; printf "\033[0m\033[?25h\n"' EXIT
    trap 'exit 1' HUP INT TERM
    stty -echo -icanon min 1 time 0
    printf '\033[?25l'
    focus=0
    esc=$(printf '\033')
    while :; do
        draw
        key=$(read_key)
        if [ "$key" = "$esc" ]; then
            case $(read_key) in
                '['|O) key=$(read_key) ;;
                *) continue ;;
            esac
            case $key in
                A|D) focus=$(((focus + 3) % 4)) ;;
                B|C) focus=$(((focus + 1) % 4)) ;;
            esac
            continue
        fi
        case $key in
            q|Q) exit 0 ;;
            ' '|'')
                case $focus in
                    0) if [ "$help" = y ]; then help=n; else help=y; fi ;;
                    1) break ;;
                    2) help=y ;;
                    3) exit 0 ;;
                esac
                ;;
        esac
    done
    stty "$saved"
    printf '\033[0m\033[?25h\n'
    trap - EXIT HUP INT TERM
}

case ${1-} in
    -h|--help) usage; exit 0 ;;
    --get)
        [ "$#" -eq 2 ] && [ "$2" = app_Help ] || fail 'Expected --get app_Help.'
        [ -f config.mak ] || fail 'Run scripts/make.sh first to generate config.mak.'
        load_config
        printf '%s\n' "$help"
        exit 0
        ;;
    --console)
        case $# in
            1) load_config; console ;;
            3)
                [ "$3" = app_Help ] || fail "Unknown module: $3"
                case $2 in
                    --enable) help=y ;;
                    --disable) help=n ;;
                    *) usage >&2; exit 1 ;;
                esac
                ;;
            *) usage >&2; exit 1 ;;
        esac
        ;;
    '') load_config; tui ;;
    *) usage >&2; exit 1 ;;
esac
save_config
