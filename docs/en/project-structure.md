# Project Structure

PanthX groups code by responsibility. The following map lists the current
implementation; it does not imply that future modules such as Lua integration
are already available.

```text
cmd/panthx/main.c             Process entry point
internal/api/api.c            Public C API adapter
internal/app/app.c            CLI orchestration
internal/config/config.c      JSON configuration parsing and validation
internal/help/help.c          English command help
internal/http/http.c          Incremental HTTP/1 request parsing
internal/server/server.c      Event loop and lifecycle
internal/server/listener.c    Listener creation and connection acceptance
internal/server/connection.c  Per-connection request and response handling
internal/platform/linux/      Linux epoll and socket adapters
internal/runtime/             Architecture-specific coroutine adapters
include/panthx/server.h       Public C API
pkg/<library>/                Pinned third-party source
scripts/                      Build, configuration, and test shell scripts
scripts/tests/                Black-box test runners
tests/<module>/               Black-box C tests and their fixtures
build/                        Ignored executable and library outputs
build_test/                   Ignored test binaries and coverage output
docs/<locale>/                Human-readable localized documentation
```

Private headers and white-box tests stay with their owning package. For
example, `internal/server/server_internal.h` is private to the server package,
and `internal/config/tests/` contains configuration unit tests. Name black-box
C tests `tests/<module>/<module>_test.c` and keep fixtures in the matching
`tests/<module>/fixtures/` directory. Shell scripts belong under `scripts/`
only; test code must not be linked into production outputs.

`internal/` contains private PanthX implementations. `pkg/` contains upstream
third-party source and is not a PanthX public API. The current server uses Linux
event and socket adapters. Lua bindings and configurable routing are not
implemented yet.
