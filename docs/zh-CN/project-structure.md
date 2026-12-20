# 项目结构

PanthX 使用按职责划分的目录。此结构图是当前约定和未来落位的参考，不代表
所有模块均已实现；只有存在代码或数据时才创建目录。

```text
cmd/panthx/main.c       进程入口和依赖组装
internal/app/           应用命令行解析与编排
internal/api/           可链接库的公开 C API 适配层
internal/help/          英文命令帮助和用法输出
internal/config/        JSON 配置解析与校验
internal/server/        服务启动、关闭和请求协调
internal/http/          HTTP 协议处理
internal/runtime/       协程调度器适配
internal/platform/      平台接口及 Linux 事件/套接字适配
internal/lua/           PanthX Lua 绑定和适配层
internal/log/           运行日志
include/panthx/         外部 C 调用方使用的公开头文件
pkg/<library>/          第三方上游源代码
configs/                配置文件
examples/               可运行示例
scripts/tests/          黑盒测试的 shell 运行脚本
tests/<module>/         C 黑盒测试及模块专属夹具
tests/help/help_test.c  CLI 黑盒测试示例
build/                  被忽略的可执行文件和库产物
build_test/             被忽略的测试程序、临时文件和覆盖率产物
docs/                   按语言组织的说明文档
```

每个 C 黑盒测试命名为 `tests/<module>/<module>_test.c`，夹具放在对应的
`tests/<module>/fixtures/`。`scripts/tests/` 下的脚本启动候选程序，
例如 `tests/help/help_test.c` 会检查 CLI 的退出码、标准输出和标准错误。
Shell 脚本只能位于 `scripts/` 下。测试代码不得链接进生产可执行文件。

每个目录应拥有一个内聚职责，依赖保持无环。`internal/` 中放置 PanthX
私有实现；`pkg/` 专用于仓库内的第三方上游代码，不代表 PanthX 公共 API。
`internal/api/` 将 `include/panthx/` 中明确声明的公开 API 适配到私有服务模块。
当前事件驱动服务仅支持 Linux；未来平台适配器放在 `internal/platform/<platform>/`。
