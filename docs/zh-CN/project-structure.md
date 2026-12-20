# 项目结构

PanthX 按职责组织代码。下表描述当前实现，不代表 Lua 集成等后续模块已经可用。

```text
cmd/panthx/main.c             进程入口
internal/api/api.c            公开 C API 适配层
internal/app/app.c            命令列编排
internal/config/config.c      JSON 配置解析与校验
internal/help/help.c          英文命令帮助
internal/http/http.c          HTTP/1 增量请求解析
internal/server/server.c      事件循环与服务生命周期
internal/server/listener.c    监听器创建和连接接收
internal/server/connection.c  单连接请求与响应处理
internal/platform/linux/      Linux epoll 与套接字适配
internal/runtime/             按架构选择的协程适配
include/panthx/server.h       公开 C API
pkg/<library>/                固定版本的第三方上游源码
scripts/                      构建、配置和测试 shell 脚本
scripts/tests/                黑盒测试运行脚本
tests/<module>/               C 黑盒测试及其夹具
build/                        被忽略的可执行文件和库产物
build_test/                   被忽略的测试程序和覆盖率产物
docs/<locale>/                面向人类读者的本地化文档
```

私有头文件和白盒测试放在所属模块内。例如，
`internal/server/server_internal.h` 仅供 server 模块使用，
`internal/config/tests/` 存放配置单元测试。C 黑盒测试命名为
`tests/<module>/<module>_test.c`，夹具放在对应的
`tests/<module>/fixtures/`。Shell 脚本只能位于 `scripts/` 下；测试代码不得
链接进生产产物。

`internal/` 存放 PanthX 私有实现；`pkg/` 存放第三方上游源码，不是 PanthX
公共 API。当前服务使用 Linux 事件和套接字适配器。Lua 绑定和可配置路由尚未实现。
