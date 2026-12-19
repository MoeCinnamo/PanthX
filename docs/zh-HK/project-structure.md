# 項目結構

PanthX 按職責劃分目錄。此結構圖是當前約定和未來落位的參考，只有存在代碼
或數據時才創建目錄。

```text
cmd/panthx/main.c       進程入口和依賴組裝
internal/app/           應用命令行解析與編排
internal/help/          英文命令幫助和用法輸出
internal/config/        JSON 配置解析與校驗
internal/server/        服務啟動、關閉和請求協調
internal/http/          HTTP 協議處理
internal/net/           套接字和連接管理
internal/event/         事件分發
internal/lua/           PanthX Lua 綁定和適配層
internal/log/           運行日誌
internal/platform/      平台適配
pkg/<library>/          第三方上游源代碼
configs/                配置文件
examples/               可運行示例
scripts/tests/          黑盒測試的 shell 執行腳本
tests/<module>/         C 黑盒測試及模組專屬夾具
tests/help/help_test.c  CLI 黑盒測試範例
docs/                   按語言組織的說明文件
```

每個 C 黑盒測試命名為 `tests/<module>/<module>_test.c`，夾具放在對應的
`tests/<module>/fixtures/`。`scripts/tests/` 下的腳本啟動候選程式，
例如 `tests/help/help_test.c` 會檢查 CLI 的結束狀態碼、標準輸出和標準錯誤。
Shell 腳本只能位於 `scripts/` 下。測試程式碼不得連結進生產可執行檔。
