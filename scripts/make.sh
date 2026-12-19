#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

fail() {
    printf '[ERROR] %s\n' "$1" >&2
    exit 1
}

usage() {
    printf '%s\n' \
        'Usage: scripts/make.sh [--console [--enable|--disable help_Help]]' \
        '       scripts/make.sh --get KEY' \
        '       scripts/make.sh --reset'
}

defaults() {
    help=y
    compression=n
    compression_level=8
    compression_lzma=n
    compression_ultra_brute=n
    strip_mode=none
}

load_config() {
    defaults
    [ -f config.mak ] || return 0
    seen_help=n
    seen_compression=n
    seen_level=n
    seen_lzma=n
    seen_ultra=n
    seen_strip=n
    cr=$(printf '\r')
    while IFS= read -r line || [ -n "$line" ]; do
        line=${line%"$cr"}
        case $line in
            ''|'#'*) continue ;;
            *=*) key=${line%%=*}; value=${line#*=} ;;
            *) fail 'Invalid config.mak entry.' ;;
        esac
        case $key:$value in
            help_Help:y|help_Help:n)
                [ "$seen_help" = n ] || fail 'Duplicate help_Help setting.'
                seen_help=y; help=$value
                ;;
            build_Compression:y|build_Compression:n)
                [ "$seen_compression" = n ] || fail 'Duplicate build_Compression setting.'
                seen_compression=y; compression=$value
                ;;
            build_CompressionLevel:[1-9])
                [ "$seen_level" = n ] || fail 'Duplicate build_CompressionLevel setting.'
                seen_level=y; compression_level=$value
                ;;
            build_CompressionLzma:y|build_CompressionLzma:n)
                [ "$seen_lzma" = n ] || fail 'Duplicate build_CompressionLzma setting.'
                seen_lzma=y; compression_lzma=$value
                ;;
            build_CompressionUltraBrute:y|build_CompressionUltraBrute:n)
                [ "$seen_ultra" = n ] || fail 'Duplicate build_CompressionUltraBrute setting.'
                seen_ultra=y; compression_ultra_brute=$value
                ;;
            build_GeneralStripMode:none|build_GeneralStripMode:debug|build_GeneralStripMode:all)
                [ "$seen_strip" = n ] || fail 'Duplicate build_GeneralStripMode setting.'
                seen_strip=y; strip_mode=$value
                ;;
            *) fail "Invalid config.mak setting: $key=$value" ;;
        esac
    done < config.mak
}

save_config() {
    tmp=$(mktemp config.mak.tmp.XXXXXX)
    trap 'rm -f "$tmp"' 0
    printf '%s\n' \
        "help_Help=$help" \
        "build_Compression=$compression" \
        "build_CompressionLevel=$compression_level" \
        "build_CompressionLzma=$compression_lzma" \
        "build_CompressionUltraBrute=$compression_ultra_brute" \
        "build_GeneralStripMode=$strip_mode" > "$tmp"
    mv -f "$tmp" config.mak
    trap - 0
    printf '[INFO] Saved config.mak.\n'
}

get_value() {
    case $1 in
        help_Help) printf '%s\n' "$help" ;;
        build_Compression) printf '%s\n' "$compression" ;;
        build_CompressionLevel) printf '%s\n' "$compression_level" ;;
        build_CompressionLzma) printf '%s\n' "$compression_lzma" ;;
        build_CompressionUltraBrute) printf '%s\n' "$compression_ultra_brute" ;;
        build_GeneralStripMode) printf '%s\n' "$strip_mode" ;;
        *) fail "Unknown configuration key: $1" ;;
    esac
}

toggle() {
    case $1 in
        help) if [ "$help" = y ]; then help=n; else help=y; fi ;;
        compression) if [ "$compression" = y ]; then compression=n; else compression=y; fi ;;
        compression_lzma)
            if [ "$compression_lzma" = y ]; then compression_lzma=n; else compression_lzma=y; fi
            ;;
        compression_ultra_brute)
            if [ "$compression_ultra_brute" = y ]; then compression_ultra_brute=n; else compression_ultra_brute=y; fi
            ;;
    esac
}

console_read() {
    printf '%s' "$1"
    IFS= read -r answer || fail 'No response. Configuration unchanged.'
}

console_compression() {
    while :; do
        printf '\nCompression Configuration\n'
        printf '  1) UPX compression: %s\n' "$compression"
        printf '  2) Compression level: %s\n' "$compression_level"
        printf '  3) LZMA: %s\n' "$compression_lzma"
        printf '  4) Ultra-Brute: %s\n' "$compression_ultra_brute"
        printf '  5) Back\n'
        console_read 'Select an option: '
        case $answer in
            1) toggle compression ;;
            2)
                console_read 'Compression level (1-9): '
                case $answer in
                    [1-9]) compression_level=$answer ;;
                    *) printf 'Enter a number from 1 to 9.\n' ;;
                esac
                ;;
            3) toggle compression_lzma ;;
            4)
                toggle compression_ultra_brute
                [ "$compression_ultra_brute" = n ] ||
                    printf 'Ultra-Brute can be very slow and takes precedence over the selected level.\n'
                ;;
            5|b|B) return ;;
            *) printf 'Invalid selection.\n' ;;
        esac
    done
}

console_general() {
    while :; do
        printf '\nGeneral Configuration\n'
        printf '  1) Command help: %s\n' "$help"
        printf '  2) Symbol handling: %s\n' "$strip_mode"
        printf '  3) Back\n'
        console_read 'Select an option: '
        case $answer in
            1)
                toggle help
                ;;
            2)
                while :; do
                    printf '\nSymbol Handling\n'
                    printf '  1) Keep all symbols\n'
                    printf '  2) Strip debug information\n'
                    printf '  3) Strip all symbols\n'
                    printf '  4) Back\n'
                    console_read 'Select an option: '
                    case $answer in
                        1) strip_mode=none; break ;;
                        2) strip_mode=debug; break ;;
                        3) strip_mode=all; break ;;
                        4|b|B) break ;;
                        *) printf 'Invalid selection.\n' ;;
                    esac
                done
                ;;
            3|b|B) return ;;
            *) printf 'Invalid selection.\n' ;;
        esac
    done
}

console() {
    while :; do
        printf '\nPanthX Build Configuration\n'
        printf '  1) Compression >\n'
        printf '  2) General >\n'
        printf '  3) Save and exit\n'
        printf '  4) Reset to defaults\n'
        printf '  5) Exit without saving\n'
        console_read 'Select an option: '
        case $answer in
            1) console_compression ;;
            2) console_general ;;
            3) return ;;
            4) defaults; printf 'Configuration reset to defaults.\n' ;;
            5|q|Q) exit 0 ;;
            *) printf 'Invalid selection.\n' ;;
        esac
    done
}

menu_size() {
    case $screen in
        main) printf 5 ;;
        compression) printf 5 ;;
        level) printf 10 ;;
        general) printf 3 ;;
        strip) printf 4 ;;
    esac
}

menu_label() {
    case $screen:$1 in
        main:0) printf 'Compression >' ;;
        main:1) printf 'General >' ;;
        main:2) printf 'Save and exit' ;;
        main:3) printf 'Reset to defaults' ;;
        main:4) printf 'Exit without saving' ;;
        compression:0) printf 'UPX compression: %s' "$compression" ;;
        compression:1) printf 'Compression level: %s' "$compression_level" ;;
        compression:2) printf 'LZMA: %s' "$compression_lzma" ;;
        compression:3) printf 'Ultra-Brute: %s' "$compression_ultra_brute" ;;
        compression:4) printf 'Back' ;;
        level:0) printf 'Level 1' ;;
        level:1) printf 'Level 2' ;;
        level:2) printf 'Level 3' ;;
        level:3) printf 'Level 4' ;;
        level:4) printf 'Level 5' ;;
        level:5) printf 'Level 6' ;;
        level:6) printf 'Level 7' ;;
        level:7) printf 'Level 8' ;;
        level:8) printf 'Level 9' ;;
        level:9) printf 'Back' ;;
        general:0) printf 'Command help (help_Help): %s' "$help" ;;
        general:1) printf 'Symbol handling: %s >' "$strip_mode" ;;
        general:2) printf 'Back' ;;
        strip:0) printf 'Keep all symbols' ;;
        strip:1) printf 'Strip debug information' ;;
        strip:2) printf 'Strip all symbols' ;;
        strip:3) printf 'Back' ;;
    esac
}

draw_tui() {
    printf '\033[H\033[2JPanthX Build Configuration\n\n'
    case $screen in
        main) printf '  Main Menu\n' ;;
        compression)
            printf '  Compression\n'
            printf '  Levels 1-9 apply unless Ultra-Brute is enabled; it can be very slow.\n'
            ;;
        level) printf '  Compression Level\n' ;;
        general) printf '  General\n' ;;
        strip) printf '  Symbol Handling\n' ;;
    esac
    i=0
    size=$(menu_size)
    while [ "$i" -lt "$size" ]; do
        label=$(menu_label "$i")
        if [ "$i" -eq "$focus" ]; then
            printf '  > \033[7m %s \033[0m\n' "$label"
        else
            printf '     %s\n' "$label"
        fi
        i=$((i + 1))
    done
    printf '\n  Up/Down: move   Space/Enter: select   q: back/cancel\n'
}

tui_select() {
    case $screen:$focus in
        main:0) screen=compression; focus=0 ;;
        main:1) screen=general; focus=0 ;;
        main:2) tui_done=y ;;
        main:3) defaults ;;
        main:4) tui_cancel=y ;;
        compression:0) toggle compression ;;
        compression:1) screen=level; focus=$((compression_level - 1)) ;;
        compression:2) toggle compression_lzma ;;
        compression:3)
            toggle compression_ultra_brute
            ;;
        compression:4) screen=main; focus=0 ;;
        level:9) screen=compression; focus=1 ;;
        level:*)
            compression_level=$((focus + 1))
            screen=compression; focus=1
            ;;
        general:0) toggle help ;;
        general:1) screen=strip; focus=0 ;;
        general:2) screen=main; focus=1 ;;
        strip:3) screen=general; focus=1 ;;
        strip:0) strip_mode=none; screen=general; focus=1 ;;
        strip:1) strip_mode=debug; screen=general; focus=1 ;;
        strip:2) strip_mode=all; screen=general; focus=1 ;;
    esac
}

tui_back() {
    case $screen in
        compression) screen=main; focus=0 ;;
        level) screen=compression; focus=1 ;;
        general) screen=main; focus=1 ;;
        strip) screen=general; focus=1 ;;
        *) tui_cancel=y ;;
    esac
}

tui() {
    [ -t 0 ] && [ -t 1 ] || fail 'A terminal is required. Use --console instead.'
    saved=$(stty -g)
    trap 'stty "$saved"; printf "\033[0m\033[?25h\n"' 0
    trap 'exit 1' HUP INT TERM
    stty -echo -icanon min 1 time 0
    printf '\033[?25l'
    screen=main
    focus=0
    tui_done=n
    tui_cancel=n
    esc=$(printf '\033')
    backspace=$(printf '\010')
    enter=$(printf '\r')
    while [ "$tui_done" = n ] && [ "$tui_cancel" = n ]; do
        draw_tui
        key=$(dd bs=1 count=1 2>/dev/null)
        if [ "$key" = "$esc" ]; then
            case $(dd bs=1 count=1 2>/dev/null) in
                '['|O)
                    key=$(dd bs=1 count=1 2>/dev/null)
                    size=$(menu_size)
                    case $key in
                        A) focus=$(((focus + size - 1) % size)) ;;
                        B) focus=$(((focus + 1) % size)) ;;
                    esac
                    ;;
            esac
            continue
        fi
        case $key in
            q|Q)
                tui_back
                ;;
            "$backspace")
                tui_back
                ;;
            ' '|''|"$enter") tui_select ;;
        esac
    done
    stty "$saved"
    printf '\033[0m\033[?25h\n'
    trap - 0 HUP INT TERM
    [ "$tui_cancel" = n ] || exit 0
}

case ${1-} in
    -h|--help) usage; exit 0 ;;
    --reset)
        [ "$#" -eq 1 ] || fail 'Usage: scripts/make.sh --reset'
        defaults
        save_config
        exit 0
        ;;
    --get)
        [ "$#" -eq 2 ] || fail 'Expected --get KEY.'
        [ -f config.mak ] || fail 'Run scripts/make.sh first to generate config.mak.'
        load_config
        get_value "$2"
        exit 0
        ;;
    --console)
        load_config
        case $# in
            1) console ;;
            3)
                [ "$3" = help_Help ] || fail "Unknown module: $3"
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
