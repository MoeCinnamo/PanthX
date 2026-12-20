# Project Structure

PanthX groups code by responsibility. This map describes current conventions
and likely placement for future code; it does not imply that every module is
implemented. Create directories only when there is code or data to put in them.

```text
cmd/panthx/main.c       Process entry point and dependency wiring
internal/app/           Application command-line parsing and orchestration
internal/api/           Public C API adapter for linkable library builds
internal/help/          English command help and usage output
internal/config/        JSON configuration parsing and validation
internal/server/        Startup, shutdown, and request coordination
internal/http/          HTTP protocol handling
internal/runtime/       Coroutine scheduler adapters
internal/platform/      Platform interfaces and Linux event/socket adapters
internal/lua/           PanthX Lua bindings and adapters
internal/log/           Operational logging
include/panthx/         Public headers for external C consumers
pkg/<library>/          Third-party upstream source
configs/                Configuration files
examples/               Runnable examples
scripts/tests/          Shell runners for black-box tests
tests/<module>/         Black-box C tests and module-specific fixtures
tests/help/help_test.c  Example CLI black-box test
build/                  Ignored executable and library outputs
build_test/             Ignored test binaries, temporary files, and coverage
docs/                   Language-organized documentation
```

Put white-box unit tests in the owning package's `tests/` subdirectory.
Name each black-box C test `tests/<module>/<module>_test.c` and store its
fixtures under `tests/<module>/fixtures/`. A runner in `scripts/tests/`
launches the candidate. `tests/help/help_test.c` checks its exit status,
stdout, and stderr against the CLI contract. Keep shell scripts under
`scripts/` only. Never link test code into the production executable.

Each directory should own one cohesive responsibility, and dependencies must
remain acyclic. `internal/` contains private PanthX implementations.
`pkg/` is reserved for third-party upstream code in this repository; it is not
a public PanthX API. `internal/api/` adapts declarations in `include/panthx/`
to private server modules. The current event-driven server is Linux-specific;
future platform adapters belong under `internal/platform/<platform>/`.
