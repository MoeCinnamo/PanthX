# 構建配置

運行 `scripts/make.sh` 使用英文 TUI，或運行 `scripts/make.sh --console`
使用英文命令行菜單。配置寫入被忽略的根目錄 `config.mak`，不應提交。
遇到不兼容的舊配置時，可使用 `scripts/make.sh --reset` 生成默認配置。

主菜單包含壓縮、通用配置、保存、重設和退出。壓縮二級菜單控制 UPX、壓縮等級、
LZMA 和 Ultra-Brute；通用配置二級菜單可設定命令幫助 (`help_Help`) 及符號處理：
保留全部、移除調試信息或移除全部符號。

默認設置：`help_Help=y`、`build_Compression=n`、`build_CompressionLevel=8`、
`build_CompressionLzma=n`、`build_CompressionUltraBrute=n`、
`build_GeneralStripMode=none`。

Ultra-Brute 很慢並取代普通等級參數。LZMA 的開關狀態會明確傳遞給 UPX。啟用
壓縮但系統未安裝 UPX 時，構建會
失敗而不會靜默跳過。`scripts/build.sh` 默認使用所有 CPU 核心，可用 `-j N`
限制並行數；只有顯式傳入 `--no-tests` 才跳過單元測試。
