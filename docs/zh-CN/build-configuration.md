# 构建配置

运行 `scripts/make.sh` 使用英文 TUI，或运行 `scripts/make.sh --console`
使用英文命令列菜单。配置写入根目录下被忽略的 `config.mak`，该文件不应提交。
遇到不兼容的旧配置时，可使用 `scripts/make.sh --reset` 生成默认配置。

主菜单顺序为通用、压缩、保存、重置和退出。通用菜单首先提供构建系统设置：
扫描 `PATH` 中的编译器并选择，也可输入绝对路径或相对于仓库根目录的路径。
随后选择构建架构 `x86_64`、`i386`、`i486`、`i586`、`i686` 或 ARM；
选择 ARM 时可进一步选择 `armv7`、`aarch64`、`armsf`（软浮点 ABI）或
`armhf`（硬浮点 ABI）。通用菜单还可设置命令帮助 (`help_Help`) 和符号处理：保留全部、
移除调试信息或移除全部符号。

在 TUI 中，选择自动检测或列表中的编译器后会返回通用菜单；输入有效编译器路径后也会返回。
路径无效或留空时仍停留在构建系统页面。

本期构建目标仅为 Linux；Linux/musl 与 ARM 构建尚未验证，因此可选架构不代表已验证支持。
macOS 和 Windows 属于后续目标。可使用
`scripts/build.sh --kind elf|shared|static` 选择产物：默认可执行文件为
`build/panthx.elf`，链接库为 `build/libpanthx.so` 和 `build/libpanthx.a`；
库 API 声明位于 `include/panthx/server.h`。交叉架构构建需要匹配的交叉编译器；
测试默认运行，目标架构无法在构建主机运行时才使用 `--no-tests`。

首次构建 llhttp 需要其固定子模块中的 Node.js/npm 依赖：在 `pkg/llhttp`
运行 `npm ci --ignore-scripts`。生成的解析器文件保留在上游忽略的构建目录中。

默认设置：

| 选项 | 默认值 |
| --- | --- |
| `build_SystemCompiler` | `auto` |
| `build_Architecture` | `x86_64` |
| `build_ArmModel` | `armv7` |
| `help_Help` | `y` |
| `build_Compression` | `n` |
| `build_CompressionLevel` | `8` |
| `build_CompressionLzma` | `n` |
| `build_CompressionUltraBrute` | `n` |
| `build_GeneralStripMode` | `none` |

启用 UPX 后，若未启用 Ultra-Brute，则使用等级 `1` 至 `9`，默认等级为
`8`。Ultra-Brute 很慢，并取代普通等级参数。LZMA 可以单独开关，其开关状态会
显式传递给 UPX。
启用压缩但系统未安装 UPX 时，构建会失败，不会静默跳过压缩。

`scripts/build.sh` 默认使用所有可用 CPU 核心，可用 `-j N` 限制并行数。
默认运行单元测试；只有显式传入 `--no-tests` 才跳过测试。测试产物统一写入被忽略的
`build_test/`。运行 `scripts/test.sh --coverage` 会启用覆盖率编译，在测试通过后生成
`gcov` 报告至 `build_test/coverage/`。
