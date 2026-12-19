# PanthX Architecture Decision Records

Record significant decisions about architecture, the toolchain, and external
dependencies here. Keep implementation details in code, tests, or commit messages.

## Recording rules

- Write the entire log in English, including the template, index, and all records.
- Assign the next sequential ID, starting at `ADR-001`. Never reuse or renumber
  an ID when a record moves or its status changes.
- Update the index and records together. Sort both by date, newest first, then
  by commit, newest first. Within a single commit, put the highest ID first.
- When a decision replaces another, mark the previous record as superseded
  and link the two records in both directions. Preserve the original context
  and trade-offs.
- Use "None" for migration steps or references that do not apply. Explain why
  when useful. Do not invent migrations or links to nonexistent pull requests.

## ADR template

```markdown
## ADR-NNN: Decision title

**Status**: Proposed | Accepted | Deprecated | Superseded

**Date**: YYYY-MM-DD

**Context**

Describe the problem, constraints, and reasons for making a decision now.

**Decision**

State the chosen approach, its scope, and how to apply it.

**Alternatives**

| Option | Benefits | Drawbacks | Reason for rejection |
| --- | --- | --- | --- |
| Alternative | Expected benefit | Cost | Conflict with a constraint |

**Consequences**

- Benefits: Expected improvements.
- Costs: Additional work or limitations.
- Risks: What could go wrong and how to mitigate it.

**Migration path**

Describe how to move from the current approach to the new one.

**References**

- PR:
- Issue:
- Affected documents:
```

## Decision index

| ADR | Date | Title | Status |
| --- | --- | --- | --- |
| [007](#adr-007-store-black-box-fixtures-separately-from-test-runners) | 2026-12-19 | Store black-box fixtures separately from test runners | Accepted |
| [006](#adr-006-organize-human-readable-documents-by-locale) | 2026-12-19 | Organize human-readable documents by locale | Accepted |
| [005](#adr-005-use-package-scoped-configuration-keys-and-package-help) | 2026-12-19 | Use package-scoped configuration keys and package help | Accepted |
| [004](#adr-004-configure-and-gate-builds-with-ash-compatible-scripts) | 2026-12-19 | Configure and gate builds with ash-compatible scripts | Accepted |
| [003](#adr-003-keep-vendored-source-in-pkg) | 2026-12-19 | Keep vendored source in pkg | Accepted |
| [002](#adr-002-organize-the-c-server-around-go-style-package-boundaries) | 2026-12-19 | Organize the C server around Go-style package boundaries | Accepted |
| [001](#adr-001-record-architecture-decisions-as-adrs) | 2026-12-19 | Record architecture decisions as ADRs | Accepted |

## ADR-007: Store black-box fixtures separately from test runners

**Status**: Accepted

**Date**: 2026-12-19

**Context**

The root `tests/` directory contained only shell runners, leaving no stable
place for black-box inputs and expected outputs. Shell files are project
scripts and must remain under `scripts/`, while tests should use checked-in
fixtures where those make inputs and expectations explicit.

**Decision**

Keep black-box C tests in the root `tests/` directory and their inputs and
expected outputs in `tests/fixtures/`. Build each test separately from the
server. For CLI tests, the shell runner launches the packaged candidate and
captures its exit status, stdout, and stderr. The C test checks those results
without calling server internals. Keep all shell scripts under `scripts/` and
invoke runners in `scripts/tests/` through `scripts/tests.sh`. White-box tests
stay in the owning package's `tests/` directory.

**Alternatives**

| Option | Benefits | Drawbacks | Reason for rejection |
| --- | --- | --- | --- |
| Keep shell runners in root `tests/` | Conventional test directory | Scatters shell scripts across the tree | Shell scripts belong under `scripts/` |
| Generate all inputs inside runners | Fewer checked-in files | Hides test cases in shell code and makes them harder to inspect or reuse | Fixtures should be real, reviewable test data |

**Consequences**

- Benefits: Black-box test inputs and expected outputs are visible as data, and
  shell-script locations are predictable.
- Costs: Test runners must resolve the repository root before reading fixtures.
- Risks: A moved runner can calculate the wrong root. Exercise the complete test
  entry point and verify fixture paths after moves.

**Migration path**

Move the existing black-box shell runners from `tests/` to `scripts/tests/`,
move reusable test data into `tests/fixtures/`, and update the central test
entry point and localized project-structure documents. No production code
changes are required.

**References**

- PR: None.
- Issue: None.
- Affected documents: [AGENTS.md](AGENTS.md),
  [docs/en/project-structure.md](docs/en/project-structure.md),
  [docs/zh-CN/project-structure.md](docs/zh-CN/project-structure.md),
  [docs/zh-HK/project-structure.md](docs/zh-HK/project-structure.md),
  [docs/ja-JP/project-structure.md](docs/ja-JP/project-structure.md).

## ADR-006: Organize human-readable documents by locale

**Status**: Accepted

**Date**: 2026-12-19

**Context**

PanthX needs human-readable guidance in multiple languages, including material
such as directory maps and build options that will evolve with the codebase.
Keeping these details in the agent guide makes that guide harder to maintain
and risks treating temporary layouts as stable requirements.

**Decision**

Organize human-readable project documentation under `docs/<locale>/`, using
BCP 47 locale tags such as `zh-CN`, `zh-HK`, `en`, and `ja-JP`. Maintain a
top-level index and corresponding language indexes. Put changeable directory
maps, module placement, and build configuration details in those documents.
Keep `AGENTS.md` focused on stable collaboration and engineering requirements
and `DECISIONS.md` focused on English architecture decisions.

**Alternatives**

| Option | Benefits | Drawbacks | Reason for rejection |
| --- | --- | --- | --- |
| Keep all guidance in `AGENTS.md` | One place to look | Mixes agent rules with evolving human documentation | Blurs ownership and creates noisy rule changes |
| Use separate unlocalized documents | Fewer duplicated files | No clear language navigation | Does not serve the project's multilingual readers |

**Consequences**

- Benefits: Readers can navigate in their language, while evolving details can
  change without rewriting stable agent rules.
- Costs: Equivalent language documents need maintenance as project behavior
  changes.
- Risks: Locales may drift. Update all equivalents when changing shared facts.

**Migration path**

Add the locale indexes and move evolving documentation into the appropriate
documents as it is written or revised. No implementation files need migration.

**References**

- PR: None.
- Issue: None.
- Affected documents: [AGENTS.md](AGENTS.md), [docs/README.md](docs/README.md).

## ADR-005: Use package-scoped configuration keys and package help

**Status**: Accepted

**Date**: 2026-12-19

**Context**

The command help implementation belongs to `internal/help`, while its
configuration key was previously named with an `app_` prefix. Shared prefixes
make ownership unclear and allow unrelated packages to collide.

**Decision**

Name package-owned configuration keys with the owning package prefix. A prefix
belongs to exactly one package or explicitly named subsystem. The help feature
is therefore `help_Help`; build-wide settings use the `build_` prefix. Store
the implementation and white-box tests in `internal/help/` and
`internal/help/tests/`. Keep the package's cross-file C entry points namespaced
as `help_Usage_*`.

**Alternatives**

| Option | Benefits | Drawbacks | Reason for rejection |
| --- | --- | --- | --- |
| Keep `app_Help` | No config migration | Misstates ownership and invites collisions | Conflicts with package-scoped names |
| Use unprefixed keys | Shorter names | No ownership boundary | Cannot safely compose package configuration |

**Consequences**

- Benefits: Configuration ownership is explicit and package prefixes cannot
  silently be reused by another package.
- Costs: Existing local `config.mak` files must be regenerated.
- Risks: Stale keys must be rejected. Use `scripts/make.sh --reset` to create a
  fresh configuration instead of accepting ambiguous aliases.

**Migration path**

Run `scripts/make.sh --reset` to regenerate the untracked `config.mak`. No
committed configuration file requires migration.

**References**

- PR: None.
- Issue: None.
- Affected documents: [AGENTS.md](AGENTS.md), [ADR-004](#adr-004-configure-and-gate-builds-with-ash-compatible-scripts).

## ADR-004: Configure and gate builds with ash-compatible scripts

**Status**: Accepted

**Date**: 2026-12-19

**Context**

Help must be removable from the executable. Developers need an interactive
configuration screen and automation on BusyBox ash and on Windows with MSYS2.

**Decision**

Use `#!/bin/sh` with LF endings, without Make. Run `scripts/make.sh` to
generate an untracked root `config.mak`. The English TUI and `--console`
write the same data. Use `--console --enable help_Help` for the default or
`--console --disable help_Help` to omit the help implementation and strings.
Read the configuration as data, never as executable shell input. Package the
candidate after linking: apply the selected symbol policy, optionally compress
with UPX, verify a compressed candidate with UPX, run unit tests, then replace
the previous executable only after success. UPX compression defaults to off;
when enabled, require the UPX executable, use level 8, and pass LZMA explicitly
on or off. Ultra-Brute takes precedence over the selected level. Keep all
symbols by default; support retaining symbols, stripping debug data, or
stripping all symbols.

With help enabled, no arguments, `help`, `-h`, and `--help` print the same
English command list. A disabled build neither compiles nor links the help
module. Until another command is implemented it exits unsuccessfully without
printing usage. Switching configurations always uses fresh object files.

Run `scripts/build.sh` with all available processors or `-j N` to cap
parallel compilation. Run `scripts/tests.sh` before publishing the candidate
unless the caller explicitly passes `--no-tests`. A failing test fails the
build and leaves the previous executable intact. Keep test binaries out of
the production link.

**Alternatives**

| Option | Benefits | Drawbacks | Reason for rejection |
| --- | --- | --- | --- |
| Make and a generated makefile | Dependency tracking | Requires Make | The build must run with ash and a compiler |
| Hide help at runtime | A single binary | Retains help data | Does not remove the module |

**Consequences**

- Benefits: CI and the terminal use the same switches and test policy.
- Costs: Each checkout needs an explicit configuration step.
- Risks: An untested build can regress. Make the bypass explicit in build output.

**Migration path**

For a fresh checkout, run `scripts/make.sh --console --enable help_Help`
before the first build. No existing build files need conversion.

**References**

- PR: None.
- Issue: None.
- Affected documents: [AGENTS.md](AGENTS.md), [ADR-002](#adr-002-organize-the-c-server-around-go-style-package-boundaries).

## ADR-003: Keep vendored source in pkg

**Status**: Accepted

**Date**: 2026-12-19

**Context**

PanthX may include upstream library source in its repository. For example,
the Lua interpreter and the PanthX bindings have different maintainers and
release cycles. Reviewers need to distinguish an upstream update from a
change to request handling.

**Decision**

Reserve `pkg/<library>/` for third-party source checked into PanthX. This is
a PanthX convention, not a Go requirement or a location for public PanthX APIs.
Keep the upstream layout, licenses, and copyright notices intact. AI agents
must obtain explicit user approval before changing vendored files.

Keep adapters, bindings, and extensions in `internal/`. For example, if Lua
is vendored, `internal/lua/` may use `pkg/lua/`. Libraries under `pkg/` must
not depend on `internal/`.

For each import or update, record the upstream source, exact version or
revision, and rationale in the relevant dependency ADR. Declare the dependency
explicitly in the build.

**Alternatives**

| Option | Benefits | Drawbacks | Reason for rejection |
| --- | --- | --- | --- |
| Mix upstream files with adapters in `internal/` | Related code is nearby | Ownership is unclear | Updating a library could overwrite PanthX changes |
| Require system packages for every library | Smaller repository | Builds depend on available packages | Does not accommodate libraries shipped as source |

**Consequences**

- Benefits: Reviewers can compare upstream releases independently of PanthX changes.
- Costs: Vendored sources increase repository size and require explicit updates.
- Risks: A local copy can fall behind upstream fixes. Use the recorded revision
  to check for updates and review any local patches when upgrading.

**Migration path**

No migration is needed. Create each library directory only when importing its
source. The Lua paths illustrate the layout; this decision does not import Lua.

**References**

- PR: None.
- Issue: None.
- Affected documents: [AGENTS.md](AGENTS.md).
- Related decision: [ADR-002](#adr-002-organize-the-c-server-around-go-style-package-boundaries).

## ADR-002: Organize the C server around Go-style package boundaries

**Status**: Accepted

**Date**: 2026-12-19

**Context**

PanthX is written in C and targets musl libc first. Networking, JSON
configuration, and Lua extensions have distinct responsibilities. Unlike Go,
C does not restrict imports by directory. A directory name alone cannot
prevent other targets from using private interfaces.

**Decision**

Wire dependencies and start the server in `cmd/panthx/main.c`. Group each
package's implementation and private headers in `internal/<package>/`.
Keep white-box tests in that package's `tests/` subdirectory and black-box
tests in the root `tests/`. Keep dependencies acyclic. Pass dependencies through
small interfaces and make error returns and resource ownership explicit.

Use `static` for file-local helpers and data. The original
`panthx_internal_<module>_` prefix is replaced by a package and a
case-sensitive module name. Use `app_script` within a package and
`app_Script` across packages, with lowerCamelCase members such as
`app_Script_parseArgs`. Declare internal interfaces only in private headers.
Build targets must not expose internal include paths or symbols to external
consumers.

**Alternatives**

| Option | Benefits | Drawbacks | Reason for rejection |
| --- | --- | --- | --- |
| Put all sources in one directory | Simple initial setup | Interface ownership is unclear | Internal dependency boundaries are hard to see |
| Group headers and implementations by file type | Fewer search paths | Private and public declarations can mix | Separates each module from its tests and interfaces |

**Consequences**

- Benefits: Maintainers can review a module's implementation, interfaces,
  and unit tests together.
- Costs: The build must distinguish production, test, and private dependencies.
- Risks: A symbol prefix cannot prevent external linkage. Review target
  visibility, install manifests, and exported symbols.

**Migration path**

There was no server code to move when this decision was made. Create directories
and build targets as features need them, not as empty placeholders.

**References**

- PR: None.
- Issue: None.
- Affected documents: [AGENTS.md](AGENTS.md).
- Guide commit: `e98849c`.

## ADR-001: Record architecture decisions as ADRs

**Status**: Accepted

**Date**: 2026-12-19

**Context**

Maintainers need both the current development rules and the reasons behind
them. The rules alone do not show which alternatives were considered or
whether the original constraints still apply.

**Decision**

Maintain numbered architecture decision records (ADRs) and an index in
`DECISIONS.md` at the repository root. Use a stable ID and title for each
heading and list the date separately. Update the log immediately after
implementing a change that affects an architecture decision. AI agents must
not rewrite `AGENTS.md` to record new decisions.

**Alternatives**

| Option | Benefits | Drawbacks | Reason for rejection |
| --- | --- | --- | --- |
| Rely on Git commit messages | No extra file | One decision can span several commits | Hard to find its current status or replacement |
| Append the history to the agent guide | One place to read | Past choices mix with current instructions | Only humans maintain the final guide, so agents cannot keep the log current there |

**Consequences**

- Benefits: The index helps maintainers find the rationale, risks, and
  affected documents for each decision.
- Costs: Every change requires keeping the index and records in sync.
- Risks: An outdated status can make an old approach appear current. Check
  statuses and links to superseding decisions during review.

**Migration path**

Start numbering records with this decision. Leave earlier commits intact
and use the template above for subsequent decisions.

**References**

- PR: None.
- Issue: None.
- Affected documents: [AGENTS.md](AGENTS.md).
- Format reference: [ai-workflow-notes DECISIONS.md](https://github.com/li-jiayue-work/ai-workflow-notes/blob/main/DECISIONS.md).
