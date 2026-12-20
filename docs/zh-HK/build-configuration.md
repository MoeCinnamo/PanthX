# 構建配置

運行 `scripts/make.sh` 使用英文 TUI，或運行 `scripts/make.sh --console`
使用英文命令行菜單。配置寫入被忽略的根目錄 `config.mak`，不應提交。
遇到不兼容的舊配置時，可使用 `scripts/make.sh --reset` 生成默認配置。

主菜單順序為通用、壓縮、保存、重設和退出。通用菜單首先提供構建系統設定：
掃描 `PATH` 中的編譯器並選擇，也可輸入絕對路徑或相對於倉庫根目錄的路徑。
然後選擇構建架構 `x86_64`、`i386`、`i486`、`i586`、`i686` 或 ARM；
選擇 ARM 時可再選 `armv7`、`aarch64`、`armsf`（軟浮點 ABI）或
`armhf`（硬浮點 ABI）。通用菜單亦可設定命令幫助 (`help_Help`) 及符號處理：保留全部、移除調試信息
或移除全部符號。

在 TUI 中，選擇自動檢測或清單中的編譯器後會返回通用菜單；輸入有效編譯器路徑後亦會返回。
路徑無效或留空時仍停留在構建系統頁面。

本期構建目標僅為 Linux；Linux/musl 與 ARM 構建尚未驗證，因此可選架構不代表已驗證支援。
macOS 和 Windows 屬於後續目標。可使用
`scripts/build.sh --kind elf|shared|static` 選擇產物：默認可執行檔為
`build/panthx.elf`，鏈接庫為 `build/libpanthx.so` 和 `build/libpanthx.a`；
庫 API 聲明位於 `include/panthx/server.h`。交叉架構構建需要相應的交叉編譯器；
測試默認運行，目標架構不能在構建主機運行時才使用 `--no-tests`。

首次構建 llhttp 需要其固定子模塊中的 Node.js/npm 依賴：在 `pkg/llhttp`
運行 `npm ci --ignore-scripts`。生成的解析器文件保留在上游忽略的構建目錄中。

默認設置：`build_SystemCompiler=auto`、`build_Architecture=x86_64`、
`build_ArmModel=armv7`、`help_Help=y`、`build_Compression=n`、`build_CompressionLevel=8`、
`build_CompressionLzma=n`、`build_CompressionUltraBrute=n`、
`build_GeneralStripMode=none`。

Ultra-Brute 很慢並取代普通等級參數。LZMA 的開關狀態會明確傳遞給 UPX。啟用
壓縮但系統未安裝 UPX 時，構建會
失敗而不會靜默跳過。`scripts/build.sh` 默認使用所有 CPU 核心，可用 `-j N`
限制並行數；只有顯式傳入 `--no-tests` 才跳過單元測試。
測試產物統一寫入被忽略的 `build_test/`。運行 `scripts/test.sh --coverage` 會啟用
覆蓋率編譯，並在測試通過後將 `gcov` 報告寫入 `build_test/coverage/`。
