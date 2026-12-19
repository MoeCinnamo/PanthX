# Project Structure

PanthX groups code by responsibility. This map describes current conventions
and likely placement for future code; it does not imply that every module is
implemented. Create directories only when there is code or data to put in them.

```text
cmd/panthx/main.c       Process entry point and dependency wiring
internal/app/           Application command-line parsing and orchestration
internal/help/          English command help and usage output
internal/config/        JSON configuration parsing and validation
internal/server/        Startup, shutdown, and request coordination
internal/http/          HTTP protocol handling
internal/net/           Socket and connection management
internal/event/         Event dispatch
internal/lua/           PanthX Lua bindings and adapters
internal/log/           Operational logging
internal/platform/      Platform-specific adapters
pkg/<library>/          Third-party upstream source
configs/                Configuration files
examples/               Runnable examples
scripts/tests/          Shell runners for black-box tests
tests/                  Black-box C tests for the built executable
tests/fixtures/         Black-box test inputs and expected outputs
docs/                   Language-organized documentation
```

Put white-box unit tests in the owning package's `tests/` subdirectory.
The runner in `scripts/tests/` launches the candidate. `tests/help_test.c`
checks its exit status, stdout, and stderr against the CLI contract.
Keep shell scripts under `scripts/` only. Never link test code into the
production executable.

Each directory should own one cohesive responsibility, and dependencies must
remain acyclic. `internal/` contains private PanthX implementations.
`pkg/` is reserved for third-party upstream code in this repository; it is not
a public PanthX API. Evaluate and record a separate decision before creating a
stable external API.
