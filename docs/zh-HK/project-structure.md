# 項目結構

PanthX 按職責組織程式碼。下表描述目前實作，不代表 Lua 整合等後續模組已經可用。

```text
cmd/panthx/main.c             進程入口
internal/api/api.c            公開 C API 適配層
internal/app/app.c            命令列編排
internal/config/config.c      JSON 設定解析與校驗
internal/help/help.c          英文命令說明
internal/http/http.c          HTTP/1 增量請求解析
internal/server/server.c      事件迴圈與服務生命週期
internal/server/listener.c    監聽器建立及連線接收
internal/server/connection.c  單一連線的請求與回應處理
internal/platform/linux/      Linux epoll 與套接字適配
internal/runtime/             按架構選擇的協程適配
include/panthx/server.h       公開 C API
pkg/<library>/                固定版本的第三方上游原始碼
scripts/                      構建、設定和測試 shell 腳本
scripts/tests/                黑盒測試執行腳本
tests/<module>/               C 黑盒測試及其夾具
build/                        被忽略的執行檔和函式庫產物
build_test/                   被忽略的測試程式和覆蓋率產物
docs/<locale>/                面向讀者的本地化文件
```

私有標頭檔和白盒測試放在所屬模組內。例如，
`internal/server/server_internal.h` 僅供 server 模組使用，
`internal/config/tests/` 存放設定單元測試。C 黑盒測試命名為
`tests/<module>/<module>_test.c`，夾具放在相應的
`tests/<module>/fixtures/`。Shell 腳本只能放在 `scripts/` 下；測試程式碼不得
連結進正式產物。

`internal/` 存放 PanthX 私有實作；`pkg/` 存放第三方上游原始碼，不是 PanthX
公開 API。目前服務使用 Linux 事件和套接字適配器。Lua 綁定和可設定路由尚未實作。
