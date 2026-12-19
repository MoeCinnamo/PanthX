# Build Configuration

Run `scripts/make.sh` for the English TUI or `scripts/make.sh --console` for
the English command-line menus. Settings are written to the ignored root
`config.mak`; do not commit it. Use `scripts/make.sh --reset` to generate
defaults when an existing configuration uses incompatible keys.

The main menu contains compression, general settings, save, reset, and exit.
The Compression submenu controls UPX, compression level, LZMA, and
Ultra-Brute. The General submenu controls command help and symbol handling:
keep all symbols, strip debug information, or strip all symbols.

Defaults:

| Setting | Default |
| --- | --- |
| `help_Help` | `y` |
| `build_Compression` | `n` |
| `build_CompressionLevel` | `8` |
| `build_CompressionLzma` | `n` |
| `build_CompressionUltraBrute` | `n` |
| `build_GeneralStripMode` | `none` |

When UPX is enabled without Ultra-Brute, the selected level from `1` to `9` is
used; the default is `8`. Ultra-Brute is very slow and takes precedence over
the regular level. LZMA is passed explicitly as enabled or disabled. If
compression is enabled but UPX is unavailable, the build fails rather than
silently omitting compression.

`scripts/build.sh` uses all available CPU cores by default; pass `-j N` to cap
parallelism. Unit tests run by default and are skipped only with an explicit
`--no-tests`.
