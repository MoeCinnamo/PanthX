<p align="center">
  <img src="logo.png" width="180" alt="PanthX logo" />
</p>

<h1 align="center">PanthX</h1>

<p align="center">
  <strong>English</strong> ·
  <a href="README_zh-CN.md">简体中文</a> ·
  <a href="README_zh-TW.md">繁體中文</a> ·
  <a href="README_ja-JP.md">日本語</a>
</p>

PanthX is a high-concurrency web server written in C. Its design takes
inspiration from Pingora and Go's package boundaries, with a focus on a small
runtime and explicit configuration.

> **Project status:** An initial Linux HTTP server is implemented. Linux/musl
> and ARM builds have not yet been verified. This is not a production-ready
> release, and no official versions have been published.

## Current Implementation

- A Linux `epoll` event loop handles nonblocking connections with coroutine
  backends selected for the target architecture.
- llhttp parses HTTP/1 requests. The initial handler supports `GET` and `HEAD`
  for `/` and `/health`; unknown paths return `404`, unsupported methods return
  `405`, and malformed requests return `400`.
- JSON configures the listen address, port, and maximum connection count.
- The build can produce an executable ELF, a shared library, or a static
  library. Unit and black-box tests run by default.

Lua request extensions, configurable routes, and performance benchmarks are
not implemented yet.

## Development Roadmap

- [x] Implement the HTTP service core and basic request handling.
- [ ] Define and validate a JSON configuration format for listen ports and
  routes. Listener address, port, and connection-count validation are
  implemented; route configuration is not.
- [ ] Define a Lua API for custom request handling.
- [ ] Publish reproducible benchmarks covering throughput, tail latency, and
  memory usage.
- [ ] Add SSL/TLS protocol support.
- [ ] Add HTTP/2 support.
- [ ] Add HTTP/3 support.
- [ ] Implement graceful shutdown and configuration reload.
- [ ] Add metrics and access logs.
- [ ] Add connection resource limits and backpressure handling.

## Build and Test

Build and test scripts are POSIX shell scripts. On Windows, run them from an
MSYS2 environment.

```sh
sh scripts/make.sh
sh scripts/build.sh -j 4
sh scripts/test.sh
```

The build configuration and output options are documented in
[docs/en/build-configuration.md](docs/en/build-configuration.md). The listed
architecture choices are build configuration targets, not verified support:
Linux/musl and ARM build validation is still pending. Windows is deferred until
the Linux build is working, and macOS is not in the current build phase.

## Design Goals

- **High concurrency:** Use nonblocking I/O and lightweight coroutines, with
  performance claims deferred until reproducible benchmarks are available.
- **Low overhead:** Keep per-connection resource use bounded and measurable.
- **Clear boundaries:** Separate protocol handling, platform I/O, runtime
  adapters, JSON configuration, and future Lua integration.
