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

PanthX is a web server designed for high concurrency. It uses JSON for routine configuration and Lua for custom request handling.

> **Project status: early design.** The server is not yet runnable. The configuration format and Lua API are still being defined.

## Configuration and Extensions

Consider a service that exposes a health check and a protected API:

- **JSON** declares the listening port and the routes for `/health` and `/api`.
- **Lua** can extend the `/api` route with a custom access rule that checks a request header.

The health check needs no script. Keeping custom logic separate makes it easy to review the routing configuration on its own.

## Design Goals

- **High concurrency:** Take inspiration from Pingora and aim for predictable latency as the number of simultaneous connections grows.
- **Low overhead:** Keep per-connection memory use small and measure CPU usage under load.
- **Modular core:** Build the server in C, target musl libc first, and keep networking, configuration, and Lua extensions in separate modules.

## Roadmap

- [ ] Implement the HTTP server core and a basic request handler.
- [ ] Define and validate JSON configuration for listeners and routes.
- [ ] Define the Lua API for custom request handling.
- [ ] Publish reproducible benchmarks covering throughput, tail latency, and memory usage.
