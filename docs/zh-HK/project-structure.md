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
tests/                  黑盒、集成和端到端測試
docs/                   按語言組織的說明文件
```

白盒單元測試放在對應包的 `tests/` 子目錄；黑盒和集成測試放在根目錄
`tests/`。測試代碼不得鏈接進生產可執行文件。
