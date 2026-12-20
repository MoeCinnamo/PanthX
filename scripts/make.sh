#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
repo_root=$(pwd)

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
    compiler=auto
    architecture=x86_64
    arm_model=armv7
    help=y
    compression=n
    compression_level=8
    compression_lzma=n
    compression_ultra_brute=n
    strip_mode=none
}

compiler_add() {
    candidate=$1
    [ -f "$candidate" ] && [ -x "$candidate" ] || return 0
    case "
$compiler_list
" in
        *"
$candidate
"*) return 0 ;;
    esac
    if [ -n "$compiler_list" ]; then
        compiler_list="$compiler_list
$candidate"
    else
        compiler_list=$candidate
    fi
}

scan_compilers() {
    compiler_list=
    old_ifs=$IFS
    IFS=:
    for directory in ${PATH-}; do
        [ -n "$directory" ] || directory=.
        case $directory in
            /*) ;;
            *) directory="$repo_root/$directory" ;;
        esac
        [ -d "$directory" ] || continue
        for candidate in "$directory"/*; do
            name=${candidate##*/}
            case $name in
                cc|c99|gcc|gcc-[0-9]*|musl-gcc|musl-gcc-[0-9]*|\
                clang|clang-[0-9]*|*-gcc|*-gcc-[0-9]*|*-clang|*-clang-[0-9]*)
                    compiler_add "$candidate"
                    ;;
            esac
        done
    done
    IFS=$old_ifs
    compiler_count=$(printf '%s\n' "$compiler_list" | awk 'NF { count++ } END { print count + 0 }')
}

compiler_at() {
    printf '%s\n' "$compiler_list" | sed -n "${1}p"
}

compiler_path_is_executable() {
    case $1 in
        /*) candidate=$1 ;;
        *) candidate="$repo_root/$1" ;;
    esac
    [ -f "$candidate" ] && [ -x "$candidate" ]
}

load_config() {
    defaults
    [ -f config.mak ] || return 0
    seen_compiler=n
    seen_architecture=n
    seen_arm_model=n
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
            build_SystemCompiler:auto)
                [ "$seen_compiler" = n ] || fail 'Duplicate build_SystemCompiler setting.'
                seen_compiler=y; compiler=$value
                ;;
            build_SystemCompiler:*)
                [ "$seen_compiler" = n ] || fail 'Duplicate build_SystemCompiler setting.'
                [ -n "$value" ] || fail 'The build_SystemCompiler setting cannot be empty.'
                seen_compiler=y; compiler=$value
                ;;
            build_Architecture:x86_64|build_Architecture:i386|build_Architecture:i486|\
            build_Architecture:i586|build_Architecture:i686|build_Architecture:arm)
                [ "$seen_architecture" = n ] || fail 'Duplicate build_Architecture setting.'
                seen_architecture=y; architecture=$value
                ;;
            build_ArmModel:armv7|build_ArmModel:aarch64|build_ArmModel:armsf|build_ArmModel:armhf)
                [ "$seen_arm_model" = n ] || fail 'Duplicate build_ArmModel setting.'
                seen_arm_model=y; arm_model=$value
                ;;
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
        "build_SystemCompiler=$compiler" \
        "build_Architecture=$architecture" \
        "build_ArmModel=$arm_model" \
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
        build_SystemCompiler) printf '%s\n' "$compiler" ;;
        build_Architecture) printf '%s\n' "$architecture" ;;
        build_ArmModel) printf '%s\n' "$arm_model" ;;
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

console_build_system() {
    scan_compilers
    while :; do
        printf '\nBuild System\n'
        printf '  Selected compiler: %s\n' "$compiler"
        printf '  1) Auto-detect\n'
        i=1
        while [ "$i" -le "$compiler_count" ]; do
            printf '  %s) %s\n' "$((i + 1))" "$(compiler_at "$i")"
            i=$((i + 1))
        done
        printf '  %s) Enter compiler path\n' "$((compiler_count + 2))"
        printf '  %s) Back\n' "$((compiler_count + 3))"
        console_read 'Select an option: '
        case $answer in
            1) compiler=auto; return ;;
            ''|*[!0-9]*) printf 'Invalid selection.\n' ;;
            *)
                if [ "$answer" -ge 2 ] && [ "$answer" -le $((compiler_count + 1)) ]; then
                    compiler=$(compiler_at "$((answer - 1))")
                    return
                elif [ "$answer" -eq $((compiler_count + 2)) ]; then
                    console_read 'Compiler path (absolute or relative to repository root): '
                    if compiler_path_is_executable "$answer"; then
                        compiler=$answer
                        return
                    fi
                    printf 'Compiler path is not an executable file.\n'
                elif [ "$answer" -eq $((compiler_count + 3)) ]; then
                    return
                else
                    printf 'Invalid selection.\n'
                fi
                ;;
        esac
    done
}

console_architecture() {
    while :; do
        printf '\nBuild Architecture\n'
        printf '  1) x86_64\n'
        printf '  2) i386\n'
        printf '  3) i486\n'
        printf '  4) i586\n'
        printf '  5) i686\n'
        printf '  6) ARM\n'
        printf '  7) Back\n'
        console_read 'Select an option: '
        case $answer in
            1) architecture=x86_64; return 0 ;;
            2) architecture=i386; return 0 ;;
            3) architecture=i486; return 0 ;;
            4) architecture=i586; return 0 ;;
            5) architecture=i686; return 0 ;;
            6) architecture=arm; return 0 ;;
            7|b|B) return 0 ;;
            *) printf 'Invalid selection.\n' ;;
        esac
    done
}

console_arm_model() {
    while :; do
        printf '\nARM Model\n'
        printf '  1) armv7\n'
        printf '  2) aarch64\n'
        printf '  3) armsf (soft-float ABI)\n'
        printf '  4) armhf (hard-float ABI)\n'
        printf '  5) Back\n'
        console_read 'Select an option: '
        case $answer in
            1) arm_model=armv7; return 0 ;;
            2) arm_model=aarch64; return 0 ;;
            3) arm_model=armsf; return 0 ;;
            4) arm_model=armhf; return 0 ;;
            5|b|B) return 0 ;;
            *) printf 'Invalid selection.\n' ;;
        esac
    done
}

console_general() {
    while :; do
        printf '\nGeneral Configuration\n'
        printf '  1) Build System: %s\n' "$compiler"
        printf '  2) Build Architecture: %s\n' "$architecture"
        if [ "$architecture" = arm ]; then
            printf '  3) ARM model: %s\n' "$arm_model"
            help_option=4
        else
            help_option=3
        fi
        strip_option=$((help_option + 1))
        back_option=$((strip_option + 1))
        printf '  %s) Command help: %s\n' "$help_option" "$help"
        printf '  %s) Symbol handling: %s\n' "$strip_option" "$strip_mode"
        printf '  %s) Back\n' "$back_option"
        console_read 'Select an option: '
        case $answer in
            1) console_build_system ;;
            2) console_architecture ;;
            3)
                if [ "$architecture" = arm ]; then console_arm_model; else toggle help; fi
                ;;
            4)
                if [ "$architecture" = arm ]; then toggle help; else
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
                fi
                ;;
            5)
                if [ "$architecture" = arm ]; then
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
                else
                    return 0
                fi
                ;;
            *)
                if [ "$answer" -eq "$back_option" ] 2>/dev/null; then return; fi
                printf 'Invalid selection.\n'
                ;;
        esac
    done
}

console() {
    while :; do
        printf '\nPanthX Build Configuration\n'
        printf '  1) General >\n'
        printf '  2) Compression >\n'
        printf '  3) Save and exit\n'
        printf '  4) Reset to defaults\n'
        printf '  5) Exit without saving\n'
        console_read 'Select an option: '
        case $answer in
            1) console_general ;;
            2) console_compression ;;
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
        general)
            if [ "$architecture" = arm ]; then printf 6; else printf 5; fi
            ;;
        compiler) printf '%s' "$((compiler_count + 3))" ;;
        architecture) printf 7 ;;
        arm_model) printf 5 ;;
        strip) printf 4 ;;
    esac
}

menu_label() {
    if [ "$screen" = compiler ]; then
        if [ "$1" -eq 0 ]; then
            printf 'Auto-detect compiler'
        elif [ "$1" -le "$compiler_count" ]; then
            printf '%s' "$(compiler_at "$1")"
        elif [ "$1" -eq $((compiler_count + 1)) ]; then
            printf 'Enter compiler path'
        else
            printf 'Back'
        fi
        return
    fi
    case $screen:$1 in
        main:0) printf 'General' ;;
        main:1) printf 'Compression' ;;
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
        architecture:0) printf 'x86_64' ;;
        architecture:1) printf 'i386' ;;
        architecture:2) printf 'i486' ;;
        architecture:3) printf 'i586' ;;
        architecture:4) printf 'i686' ;;
        architecture:5) printf 'ARM' ;;
        architecture:6) printf 'Back' ;;
        arm_model:0) printf 'armv7' ;;
        arm_model:1) printf 'aarch64' ;;
        arm_model:2) printf 'armsf (soft-float ABI)' ;;
        arm_model:3) printf 'armhf (hard-float ABI)' ;;
        arm_model:4) printf 'Back' ;;
        strip:0) printf 'Keep all symbols' ;;
        strip:1) printf 'Strip debug information' ;;
        strip:2) printf 'Strip all symbols' ;;
        strip:3) printf 'Back' ;;
    esac
    if [ "$screen" = general ]; then
        case $1 in
            0) printf 'Build System: %s' "$compiler" ;;
            1) printf 'Build Architecture: %s' "$architecture" ;;
            2)
                if [ "$architecture" = arm ]; then
                    printf 'ARM model: %s' "$arm_model"
                else
                    printf 'Command help (help_Help): %s' "$help"
                fi
                ;;
            3)
                if [ "$architecture" = arm ]; then
                    printf 'Command help (help_Help): %s' "$help"
                else
                    printf 'Symbol handling: %s' "$strip_mode"
                fi
                ;;
            4)
                if [ "$architecture" = arm ]; then
                    printf 'Symbol handling: %s' "$strip_mode"
                else
                    printf 'Back'
                fi
                ;;
            5) printf 'Back' ;;
        esac
    fi
}

terminal_columns() {
    dimensions=$(stty size 2>/dev/null) || dimensions=
    set -- $dimensions
    columns=${2-${COLUMNS-80}}
    case $columns in
        ''|*[!0-9]*|0) columns=80 ;;
    esac
    printf '%s\n' "$columns"
}

terminal_rows() {
    dimensions=$(stty size 2>/dev/null) || dimensions=
    set -- $dimensions
    rows=${1-${LINES-24}}
    case $rows in
        ''|*[!0-9]*|0) rows=24 ;;
    esac
    printf '%s\n' "$rows"
}

screen_path() {
    case $screen in
        main) printf 'Main Menu' ;;
        compression) printf 'Main Menu > Compression' ;;
        level) printf 'Main Menu > Compression > Compression Level' ;;
        general) printf 'Main Menu > General' ;;
        compiler) printf 'Main Menu > General > Build System' ;;
        architecture) printf 'Main Menu > General > Build Architecture' ;;
        arm_model) printf 'Main Menu > General > ARM Model' ;;
        strip) printf 'Main Menu > General > Symbol Handling' ;;
    esac
}

menu_has_submenu() {
    case $screen:$1 in
        main:0|main:1|compression:1|general:0|general:1)
            return 0
            ;;
        general:2)
            [ "$architecture" = arm ]
            ;;
        general:3)
            [ "$architecture" != arm ]
            ;;
        general:4)
            [ "$architecture" = arm ]
            ;;
        *)
            return 1
            ;;
    esac
}

draw_tui_rule() {
    rule_row=$1
    rule_style=$2
    rule_column=0
    case $rule_style in
        overline)
            printf '\033[%s;1H\033[48;2;11;14;17m\033[38;2;36;50;64m\033[53m%*s\033[55m' \
                "$rule_row" "$columns" ''
            ;;
        underline)
            printf '\033[%s;1H\033[48;2;11;14;17m\033[38;2;36;50;64m' "$rule_row"
            while [ "$rule_column" -lt "$columns" ]; do
                printf '_'
                rule_column=$((rule_column + 1))
            done
            ;;
    esac
}

draw_tui_header() {
    columns=$(terminal_columns)
    path=$(screen_path)
    title='PanthX Build Configuration'
    title_column=$((columns - ${#title} - 1))
    path_width=$((title_column - 3))
    [ "$path_width" -ge 0 ] || path_width=0
    printf '\033[48;2;11;14;17m\033[H\033[2J\033[1;1H\033[48;2;18;25;32m%*s' \
        "$columns" ''
    printf '\033[1;3H\033[38;2;158;180;200m%.*s' \
        "$path_width" "$path"
    draw_tui_rule 2 overline
    if [ "$columns" -ge "$((${#title} + 4))" ]; then
        printf '\033[1;%sH\033[38;2;120;220;232m%s' "$title_column" "$title"
    fi
}

draw_tui() {
    draw_tui_header
    columns=$(terminal_columns)
    rows=$(terminal_rows)
    menu_start=4
    message=
    second_message=
    case $screen in
        compression)
            message='Levels 1-9 apply unless Ultra-Brute is enabled; it can be very slow.'
            ;;
        compiler)
            message="Current compiler: $compiler"
            if [ -n "$compiler_notice" ]; then
                second_message=$compiler_notice
                menu_start=4
            fi
            ;;
    esac
    if [ -n "$message" ]; then
        message_width=$((columns - 2))
        [ "$message_width" -ge 1 ] || message_width=1
        printf '\033[3;1H\033[48;2;11;14;17m\033[38;2;226;241;248m\033[2K  %.*s' \
            "$message_width" "$message"
    fi
    if [ -n "$second_message" ]; then
        printf '\033[4;1H\033[48;2;11;14;17m\033[38;2;226;241;248m\033[2K  %s' \
            "$second_message"
        menu_start=5
    fi
    size=$(menu_size)
    gap_index=2
    if [ "$screen" != main ]; then
        gap_index=$((size - 1))
    fi
    available=$((rows - menu_start - 2))
    if [ "$available" -lt 1 ]; then
        menu_start=$((rows - 3))
        available=1
    fi
    offset=0
    if [ "$size" -gt "$available" ]; then
        offset=$((focus - available / 2))
        [ "$offset" -ge 0 ] || offset=0
        max_offset=$((size - available))
        [ "$offset" -le "$max_offset" ] || offset=$max_offset
    fi
    stop=$((offset + available))
    [ "$stop" -le "$size" ] || stop=$size
    label_width=$((columns - 9))
    [ "$label_width" -ge 1 ] || label_width=1
    submenu_label_width=0
    i=0
    while [ "$i" -lt "$size" ]; do
        if menu_has_submenu "$i"; then
            label=$(menu_label "$i")
            label_length=${#label}
            [ "$label_length" -le "$label_width" ] ||
                label_length=$label_width
            if [ "$label_length" -gt "$submenu_label_width" ]; then
                submenu_label_width=$label_length
            fi
        fi
        i=$((i + 1))
    done
    submenu_arrow_column=$((submenu_label_width + 8))
    i=$offset
    row=$menu_start
    while [ "$i" -lt "$stop" ]; do
        if [ "$i" -eq "$gap_index" ]; then
            row=$((row + 1))
        fi
        label=$(menu_label "$i")
        if [ "$i" -eq "$focus" ]; then
            printf '\033[%s;1H\033[48;2;26;43;54m\033[38;2;226;241;248m\033[2K  > %-*.*s    ' \
                "$row" "$label_width" "$label_width" "$label"
        else
            printf '\033[%s;1H\033[48;2;11;14;17m\033[38;2;226;241;248m\033[2K     %-*.*s' \
                "$row" "$label_width" "$label_width" "$label"
        fi
        if menu_has_submenu "$i"; then
            if [ "$i" -eq "$focus" ]; then
                printf '\033[%s;%sH\033[48;2;26;43;54m\033[38;2;226;241;248m>' \
                    "$row" "$submenu_arrow_column"
            else
                printf '\033[%s;%sH\033[48;2;11;14;17m\033[38;2;226;241;248m>' \
                    "$row" "$submenu_arrow_column"
            fi
        fi
        i=$((i + 1))
        row=$((row + 1))
    done
    left_hint='Up/Down: move'
    center_hint='Space/Enter: select'
    right_hint='q: back/cancel'
    center_column=$(((columns - ${#center_hint}) / 2 + 1))
    right_column=$((columns - ${#right_hint} - 1))
    left_width=$((center_column - 4))
    center_width=$((right_column - center_column - 1))
    [ "$left_width" -ge 1 ] || left_width=1
    [ "$center_width" -ge 1 ] || center_width=1
    footer_line=$((rows - 1))
    draw_tui_rule "$footer_line" underline
    printf '\033[%s;1H\033[48;2;18;25;32m\033[38;2;82;98;115m\033[2K  %-.*s' \
        "$rows" "$left_width" "$left_hint"
    printf '\033[%s;%sH\033[38;2;82;98;115m%.*s' \
        "$rows" "$center_column" "$center_width" "$center_hint"
    printf '\033[%s;%sH\033[38;2;82;98;115m%s' \
        "$rows" "$right_column" "$right_hint"
}

tui_compiler_path() {
    selected=n
    stty "$saved"
    draw_tui_header
    printf '\033[3;1H\033[48;2;11;14;17m\033[38;2;226;241;248m\033[2K  Compiler path (absolute or relative to repository root): '
    IFS= read -r answer || answer=
    if [ -n "$answer" ]; then
        if compiler_path_is_executable "$answer"; then
            compiler=$answer
            compiler_notice=
            selected=y
        else
            compiler_notice='Compiler path is not an executable file.'
        fi
    fi
    stty -echo -icanon min 1 time 0
    [ "$selected" = y ]
}

tui_select() {
    if [ "$screen" = general ]; then
        if [ "$focus" -eq 0 ]; then
            scan_compilers
            compiler_notice=
            screen=compiler
            focus=0
        elif [ "$focus" -eq 1 ]; then
            screen=architecture
            focus=0
        elif [ "$architecture" = arm ] && [ "$focus" -eq 2 ]; then
            screen=arm_model
            focus=0
        elif [ "$architecture" = arm ] && [ "$focus" -eq 3 ]; then
            toggle help
        elif [ "$architecture" = arm ] && [ "$focus" -eq 4 ]; then
            screen=strip
            focus=0
        elif [ "$architecture" = arm ] && [ "$focus" -eq 5 ]; then
            screen=main
            focus=0
        elif [ "$architecture" != arm ] && [ "$focus" -eq 2 ]; then
            toggle help
        elif [ "$architecture" != arm ] && [ "$focus" -eq 3 ]; then
            screen=strip
            focus=0
        else
            screen=main
            focus=0
        fi
        return
    fi
    case $screen:$focus in
        main:0) screen=general; focus=0 ;;
        main:1) screen=compression; focus=0 ;;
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
        compiler:0)
            compiler=auto
            screen=general
            focus=0
            ;;
        compiler:*)
            if [ "$focus" -le "$compiler_count" ]; then
                compiler=$(compiler_at "$focus")
                screen=general
                focus=0
            elif [ "$focus" -eq $((compiler_count + 1)) ]; then
                if tui_compiler_path; then
                    screen=general
                    focus=0
                fi
            else
                screen=general; focus=0
            fi
            ;;
        architecture:0) architecture=x86_64; screen=general; focus=1 ;;
        architecture:1) architecture=i386; screen=general; focus=1 ;;
        architecture:2) architecture=i486; screen=general; focus=1 ;;
        architecture:3) architecture=i586; screen=general; focus=1 ;;
        architecture:4) architecture=i686; screen=general; focus=1 ;;
        architecture:5) architecture=arm; screen=general; focus=1 ;;
        architecture:6) screen=general; focus=1 ;;
        arm_model:0) arm_model=armv7; screen=general; focus=2 ;;
        arm_model:1) arm_model=aarch64; screen=general; focus=2 ;;
        arm_model:2) arm_model=armsf; screen=general; focus=2 ;;
        arm_model:3) arm_model=armhf; screen=general; focus=2 ;;
        arm_model:4) screen=general; focus=2 ;;
        strip:3)
            screen=general
            if [ "$architecture" = arm ]; then focus=4; else focus=3; fi
            ;;
        strip:0)
            strip_mode=none
            screen=general
            if [ "$architecture" = arm ]; then focus=4; else focus=3; fi
            ;;
        strip:1)
            strip_mode=debug
            screen=general
            if [ "$architecture" = arm ]; then focus=4; else focus=3; fi
            ;;
        strip:2)
            strip_mode=all
            screen=general
            if [ "$architecture" = arm ]; then focus=4; else focus=3; fi
            ;;
    esac
}

tui_back() {
    case $screen in
        compression) screen=main; focus=1 ;;
        level) screen=compression; focus=1 ;;
        general) screen=main; focus=0 ;;
        compiler) screen=general; focus=0 ;;
        architecture) screen=general; focus=1 ;;
        arm_model) screen=general; focus=2 ;;
        strip)
            screen=general
            if [ "$architecture" = arm ]; then focus=4; else focus=3; fi
            ;;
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
    compiler_count=0
    compiler_notice=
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
