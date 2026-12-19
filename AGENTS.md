# PanthX Agent Guide

> **Frozen human-maintained file.** This guide is finalized. AI agents MUST NOT
> edit, reformat, regenerate, rename, replace, move, or delete it, directly or
> through tools, scripts, or other agents. Report proposed changes in chat for
> a human maintainer to apply.

PanthX is a high-concurrency web server written in C. Follow Go's approach to
simplicity, package boundaries, composition, and explicit errors. Use C and
POSIX mechanisms to implement those ideas. Target musl libc first. Use JSON
for configuration and Lua for custom request handling.

MUST and MUST NOT are requirements. SHOULD indicates a default; explain any
exception. MAY indicates an option.

## 1. Before changing the repository

1. Read and acknowledge this guide. Before writing or modifying code, read
   `.skills/karpathy-guidelines/SKILL.md` and apply it to the task. If missing,
   try to install it with permission. If installation fails, continue with the
   four rules below and check assumptions with the user at each decision point.
2. Inspect the working tree, relevant callers, headers, tests, and Git history
   (including `git blame` where useful). State assumptions. Ask only about
   unresolved choices. For deep clarification, read `.skills/grill-me/SKILL.md`
   and invoke the Skill tool with `grilling`. If unavailable, disclose that and
   ask focused questions directly.
3. **Approval gate:** Before writing files or presenting a complete replacement,
   summarize the affected files, functions or modules, purpose, and verification
   plan. Wait for explicit user confirmation. Read-only inspection is allowed.
   Stop and seek fresh approval if the scope changes.
4. Propose or create a dedicated branch before editing. Branch names MUST
   identify the change type and affected project area. Use
   `docs(<area>)/<description>` for documentation, `fix(bug)/<description>` for
   bug fixes, `feature(<area>)/<description>` for new features, and
   `fix(<area>)/<description>` for other issue fixes. Do not use tool or agent
   prefixes such as `codex/` or `claude/`. Honor the user's branch name.
   Preserve existing work, including untracked files. Never discard user
   changes to roll back agent work. Use isolated commits for recovery.

Apply these four rules even when the skill is unavailable:

- **Think first.** Explain assumptions and consequences. Do not change or
  extract a numeric constant until its meaning and impact are clear.
- **Keep it simple.** Solve the current problem without speculative features.
- **Change only what was requested.** Apply these rules locally to touched
  legacy code. Do not reformat, rename, or refactor unrelated code.
- **Define success.** Choose observable checks before editing, then verify
  the result against them.

## 2. Organize C code like Go packages

Group files by responsibility, not by file extension. A directory owns one
cohesive module and may contain several C translation units. Keep the
dependency graph acyclic. Name modules for what they do, not `utils` or
`common`. Create directories only when there is code or data to put in them.

The evolving directory map and module placement are documented under
`docs/<locale>/`; see [docs/README.md](docs/README.md). Do not maintain a
project tree in this guide. Put white-box unit tests in the owning package's
`tests/` directory. Organize black-box tests by module under the root
`tests/` directory. Name each C test `tests/<module>/<module>_test.c` and keep
its fixtures under `tests/<module>/fixtures/`, for example
`tests/help/help_test.c`. Keep shell runners under `scripts/tests/`. Shell
scripts MUST only be stored under `scripts/`. Never link test code into the
production executable.

- Keep `main.c` thin. Put all application-only implementations and private
  headers under `internal/`. Keep protocol logic separate from system I/O.
- Prefer small, caller-focused interfaces. Pass dependencies explicitly through
  parameters or context structs. Prefer composition and direct calls. Use a
  documented function table only for interchangeable implementations.
- Avoid simulated inheritance, opaque macros, implicit linker registration,
  and mutable global state. Break cycles by moving responsibility or passing
  a narrow dependency, not by creating a catch-all module.
- Do not expose an external library by default. If a public API is approved,
  keep its implementation outside `internal/` (e.g., `lib/`) and install only
  its public headers under `include/panthx/`.

### Third-party source (ADR-003)

PanthX reserves `pkg/<library>/` for third-party source included in this
repository. This is a project convention, not a public API directory.

- Preserve the upstream layout, license files, and copyright notices. Agents
  MUST NOT change vendored files without explicit user approval.
- Keep PanthX adapters and extensions in `internal/`. For example,
  `internal/lua/` may depend on `pkg/lua/`, never the reverse. Code under
  `pkg/` MUST NOT depend on `internal/`.
- Record the upstream source, exact version or revision, and reason for each
  import or update in the relevant ADR. Declare the dependency in the build.

### Enforce boundaries in C

C does not enforce Go's `internal/` import rule. Apply all three controls:

1. **Source:** Use `static` for file-local helpers and file-scope data. Declare
   cross-file internal functions in private headers. Never include a `.c` file
   or bypass a module's header with a local `extern` declaration.
2. **Build:** Keep internal include paths private to consuming project targets
   (CMake `PRIVATE`, never `PUBLIC` or `INTERFACE`). Do not install private
   headers, publish internal link targets, or export internal symbols as public
   ABI. External consumers MUST NOT include or link internal modules directly.
3. **Names:** Use a lowercase package name, then a module whose first
   letter indicates visibility: `app_script` within the package, `app_Script`
   across packages. Append a lowerCamelCase member after an underscore, as
   in `app_script_parseArgs` or `app_Script_example`. Use uppercase namespaced
   macros and constants. Avoid reserved identifiers such as `__name` and
   `_Name`. Capitalization does not grant public ABI access or replace `static`.

Configuration keys MUST be prefixed by exactly one owning package or
subsystem, such as `help_Help` or `build_Compression`. Distinct packages MUST
NOT reuse the same prefix. Parsers MUST reject duplicate, unknown, or invalid
keys and MUST treat configuration as data, never executable shell input.

## 3. Errors, ownership, and concurrency

- Check every fallible operation, including allocation, I/O, system calls, and
  synchronization. Return explicit errors and preserve the original failure
  during cleanup. Follow the existing startup and shutdown error paths.
- The acquiring scope releases each resource unless ownership is explicitly
  transferred. Document ownership and lifetimes at module boundaries. On all
  exits release memory, descriptors, and locks exactly once. A shared
  `cleanup:` label is appropriate for partial initialization.
- Schedule independent work concurrently. Use nonblocking I/O for independent
  connections and bounded parallel workers for independent CPU work. Do not
  create a thread per task. Preserve ordering where data, protocol state, or
  lifecycle dependencies require it.
- Define who owns shared state. Use appropriate locks, atomics, or semaphores
  for shared mutations. Account for reentrancy, backpressure, and shutdown.
- Do not assume a glibc-sized thread stack. For deep recursion or large local
  arrays, explicitly size the stack with `pthread_attr_setstacksize()` and
  check the result before creating the thread.

## 4. Portability and build rules

Use ISO C and POSIX interfaces first. The following are **project restrictions**,
even if a particular libc version happens to provide an extension.

| Do not use | Preferred approach |
| --- | --- |
| `strdupa` | Check `strdup` and release the copy with `free` |
| `asprintf`, `vasprintf` | Check the length, allocate, and format with bounded `snprintf` or `vsnprintf`; use `va_copy` for each pass and pair it with `va_end` |
| `qsort_r` | Use `qsort` when the comparator needs no external context |
| `getpt` | Use `posix_openpt` |
| `error`, `error_at_line`, `<error.h>` | Report the error through the project logger and propagate the failure |
| `fts_*`, `<fts.h>` | Use `nftw` or explicit `opendir` / `readdir` / `closedir` traversal |
| `obstack`, `argp`, their headers, or `<sys/cdefs.h>` | Use standard allocation, POSIX option parsing, and self-contained declarations |
| `MAXNAMLEN`, `MSG_TRYHARD` | Use `NAME_MAX` when defined or query the path limit; use portable socket flags |
| `%Ld` for `long long` | Use `%lld` |
| Assigning to `stdin`, `stdout`, or `stderr` | Check the result of `freopen` for redirection |

- Each source MUST include what it uses directly. Every header MUST compile
  on its own and use an include guard or `#pragma once`. Group includes by
  own header, standard/POSIX headers, third-party headers, then project headers.
- Prefer `-D_POSIX_C_SOURCE=200809L` where applicable. Use feature-test macros
  such as `_XOPEN_SOURCE` and build-time capability checks. Do not branch on
  `__GLIBC__` or depend on glibc symbol versions.
- Use `#!/bin/sh` scripts compatible with BusyBox ash and MSYS2 on Windows.
  Use `scripts/make.sh` to generate the untracked root `config.mak` and
  `scripts/build.sh` to compile without Make. Update its source list when
  adding modules. Run `scripts/tests.sh` by default and fail the build on
  test failure. Only an explicit `--no-tests` may bypass the gate.
  Prefer libc and explicitly declare every external dependency. Enable
  `-Wall -Wextra -Wpedantic` and aim for zero warnings.
- Match the deployment toolchain in development and CI. Build and test with
  musl (e.g., `musl-gcc` or `x86_64-linux-musl-gcc`). A glibc build alone
  cannot qualify a musl release. Prefer `-static` for embedded and container
  builds when all dependencies support static linking.

## 5. Human-readable documentation

- Put user- and developer-facing documents under `docs/<locale>/`, such as
  `docs/zh-CN/`, `docs/zh-HK/`, `docs/en/`, and `docs/ja-JP/`. Use BCP 47 locale
  tags and update the [documentation index](docs/README.md).
- Keep equivalent multilingual documents aligned where practical.
- Put changeable directory maps, module placement, and detailed build options
  in the relevant documents, not in this guide.
- Keep `DECISIONS.md` for English architecture, toolchain, and dependency
  records rather than general user documentation.

## 6. Comments and messages

- Write comments in source code and scripts in English, preferably with ASCII
  punctuation. Explain non-obvious constraints and reasoning, not the statement
  itself. Mark musl
  workarounds with `[musl-compat]` and explain the portability issue.
- Document every public function declaration: purpose, parameters, ownership,
  return value, and possible errors. For example:

```c
// Load JSON from path into the caller-owned cfg without changing it on failure.
// Return 0 on success, CONFIG_JSON_IO on read failure, or CONFIG_JSON_INVALID on invalid input.
int config_Json_load(config_Json *cfg, const char *path);
```

- Write developer and operator logs in English. Start each message with
  `[ERROR] `, `[WARN] `, or `[INFO] `, including exactly one trailing space.
- Write command help and build configuration prompts (TUI and console) in
  English. Use Chinese or the active locale for other interactive messages.

## 7. Decisions, verification, and commits

- The ADR template, index, and all decision records MUST be written in English.
- Record architecture, toolchain, and external dependency decisions in the
  root [DECISIONS.md](DECISIONS.md). Update it immediately after changing
  business logic, before moving to another task. Use its ADR template and
  index. For a change covered by an existing decision, update that record
  as needed rather than inventing a new decision.
- Use stable `## ADR-NNN: Title` headings, a separate ISO date, and explicit
  rationale, alternatives, trade-offs, and risks. Keep the index and records
  newest first by date, then commit order. Never reuse a number.
- For code changes, compile first. Resolve build errors before developing new
  features. On compiler warnings, pause, report them, and ask before fixing
  them. Verify with the target musl toolchain and run focused tests.
- Present evidence before asking whether the result meets expectations:
  build and warning counts, tests, relevant sanitizer or static checks,
  changed files, and any runtime output the user should inspect. For docs,
  check formatting, links, and consistency. State what could not be verified.
- Commit each completed subtask separately. Stage only approved changes and
  describe both the change and verification evidence in the commit message.
  Do not push unless explicitly requested.
