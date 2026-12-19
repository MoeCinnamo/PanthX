# 构建配置

运行 `scripts/make.sh` 使用英文 TUI，或运行 `scripts/make.sh --console`
使用英文命令列菜单。配置写入根目录下被忽略的 `config.mak`，该文件不应提交。
遇到不兼容的旧配置时，可使用 `scripts/make.sh --reset` 生成默认配置。

主菜单分为压缩、通用配置、保存、重置和退出。压缩二级菜单控制 UPX 开关、
压缩等级、LZMA 和 Ultra-Brute；通用配置二级菜单可设置命令帮助
(`help_Help`) 并控制符号处理：保留全部、移除调试信息或移除全部符号。

默认设置：

| 选项 | 默认值 |
| --- | --- |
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
默认运行单元测试；只有显式传入 `--no-tests` 才跳过测试。
