# 项目结构

PanthX 使用按职责划分的目录。此结构图是当前约定和未来落位的参考，不代表
所有模块均已实现；只有存在代码或数据时才创建目录。

```text
cmd/panthx/main.c       进程入口和依赖组装
internal/app/           应用命令行解析与编排
internal/help/          英文命令帮助和用法输出
internal/config/        JSON 配置解析与校验
internal/server/        服务启动、关闭和请求协调
internal/http/          HTTP 协议处理
internal/net/           套接字和连接管理
internal/event/         事件分发
internal/lua/           PanthX Lua 绑定和适配层
internal/log/           运行日志
internal/platform/      平台适配
pkg/<library>/          第三方上游源代码
configs/                配置文件
examples/               可运行示例
scripts/tests/          黑盒测试的 shell 运行脚本
tests/                  针对构建产物的 C 黑盒测试
tests/fixtures/         黑盒测试输入和预期输出
docs/                   按语言组织的说明文档
```

白盒单元测试放在对应包的 `tests/` 子目录。黑盒测试由 `scripts/tests/`
下的脚本启动候选程序，再由 `tests/help_test.c` 检查退出码、标准输出和
标准错误。Shell 脚本只能位于 `scripts/` 下。测试代码不得链接进生产可执行文件。

每个目录应拥有一个内聚职责，依赖保持无环。`internal/` 中放置 PanthX
私有实现；`pkg/` 专用于仓库内的第三方上游代码，不代表 PanthX 公共 API。
若未来需要对外的稳定 API，应单独评估并记录决策。
