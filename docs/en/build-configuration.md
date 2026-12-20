# Build Configuration

Run `scripts/make.sh` for the English TUI or `scripts/make.sh --console` for
the English command-line menus. Settings are written to the ignored root
`config.mak`; do not commit it. Use `scripts/make.sh --reset` to generate
defaults when an existing configuration uses incompatible keys.

The main menu contains General, Compression, save, reset, and exit. General
starts with Build System, which scans compiler executables in `PATH` and lets
you select one or enter an absolute path or a path relative to the repository
root. Build Architecture selects `x86_64`, `i386`, `i486`, `i586`, `i686`, or
ARM. ARM adds a model selector for `armv7`, `aarch64`, `armsf` (soft-float ABI),
or `armhf` (hard-float ABI). General also controls command help and symbol handling:
keep all symbols, strip debug information, or strip all symbols.
In the TUI, choosing auto-detection or a listed compiler returns to General.
Entering a valid compiler path also returns to General; an invalid or empty
path leaves the Build System screen open.

This build phase targets Linux only. Linux/musl and ARM builds have not yet
been verified, so the selectable architecture options are not a verified
support matrix. macOS and Windows remain future targets.
Linux output can be selected with `scripts/build.sh --kind elf|shared|static`:
the default executable is `build/panthx.elf`, and linkable libraries are
`build/libpanthx.so` and `build/libpanthx.a`. The library API is declared in
`include/panthx/server.h`. Cross-architecture builds require a matching
cross-compiler; tests run by default, so use `--no-tests` only when the target
cannot run on the build host.

Defaults:

| Setting | Default |
| --- | --- |
| `build_SystemCompiler` | `auto` |
| `build_Architecture` | `x86_64` |
| `build_ArmModel` | `armv7` |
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

The first llhttp build requires Node.js/npm dependencies from its pinned
submodule: run `npm ci --ignore-scripts` in `pkg/llhttp`. Generated parser files
stay in the ignored upstream build directory.

`scripts/build.sh` uses all available CPU cores by default; pass `-j N` to cap
parallelism. Unit tests run by default and are skipped only with an explicit
`--no-tests`. Test artifacts are written under the ignored `build_test/`
directory. Run `scripts/test.sh --coverage` to build with coverage
instrumentation, run the tests, and generate a `gcov` report under
`build_test/coverage/`.
