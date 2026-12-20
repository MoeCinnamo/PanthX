<p align="center">
  <img src="logo.png" width="180" alt="玄豹标志" />
</p>

<h1 align="center">玄豹</h1>

<p align="center">
  <a href="README.md">English</a> ·
  <strong>简体中文</strong> ·
  <a href="README_zh-TW.md">繁體中文</a> ·
  <a href="README_ja-JP.md">日本語</a>
</p>

玄豹（PanthX）是一款以 C 编写、面向高并发的 Web 服务端。设计参考
Pingora 与 Go 的包边界，侧重轻量运行时和明确的配置。

> **项目状态：** 已实现初版 Linux HTTP 服务。Linux/musl 与 ARM 构建尚未
> 验证；项目尚未达到生产就绪状态，也没有正式发行版本。

## 当前实现

- 使用 Linux `epoll` 事件循环处理非阻塞连接，并按目标架构选择协程后端。
- 使用 llhttp 解析 HTTP/1 请求。基础处理器支持 `/` 和 `/health` 的
  `GET`、`HEAD`；未知路径返回 `404`，不支持的方法返回 `405`，格式错误的
  请求返回 `400`。
- 使用 JSON 配置监听地址、端口和最大连接数。
- 构建可生成 ELF 可执行文件、动态库或静态库；默认运行单元测试和黑盒测试。

Lua 请求扩展、可配置路由和性能基准测试尚未实现。

## 开发路线图

- [x] 实现 HTTP 服务核心与基础请求处理。
- [ ] 定义监听端口和路由的 JSON 配置格式，并支持配置校验。当前已校验监听
  地址、端口和最大连接数；路由配置尚未实现。
- [ ] 定义用于自定义请求处理的 Lua API。
- [ ] 发布可复现的基准测试，涵盖吞吐量、尾延迟和内存占用。
- [ ] 支持 SSL/TLS 协议。
- [ ] 支持 HTTP/2 协议。
- [ ] 支持 HTTP/3 协议。
- [ ] 实现优雅关闭与配置重载。
- [ ] 增加指标与访问日志。
- [ ] 增加连接资源限制与背压处理。

## 构建与测试

构建和测试脚本使用 POSIX shell。Windows 环境请通过 MSYS2 运行。

```sh
sh scripts/make.sh
sh scripts/build.sh -j 4
sh scripts/test.sh
```

构建配置和产物选项见[构建配置文档](docs/zh-CN/build-configuration.md)。
可选架构目前只是构建配置目标，并不代表已验证支持；Linux/musl 与 ARM
构建验证仍待完成。Linux 构建跑通后再考虑 Windows；macOS 不属于当前构建阶段。

## 设计目标

- **高并发：** 使用非阻塞 I/O 和轻量协程；在提供可复现基准测试前不宣称性能结果。
- **低开销：** 控制并测量每个连接的资源占用。
- **清晰边界：** 分离协议处理、平台 I/O、运行时适配、JSON 配置和未来的 Lua 集成。
