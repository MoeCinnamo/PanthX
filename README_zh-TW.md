<p align="center">
  <img src="logo.png" width="180" alt="玄豹標誌" />
</p>

<h1 align="center">玄豹</h1>

<p align="center">
  <a href="README.md">English</a> ·
  <a href="README_zh-CN.md">简体中文</a> ·
  <strong>繁體中文</strong> ·
  <a href="README_ja-JP.md">日本語</a>
</p>

玄豹（PanthX）是一款以 C 撰寫、面向高併發的 Web 伺服器。設計參考
Pingora 與 Go 的套件邊界，著重輕量執行時與明確設定。

> **專案狀態：** 已實作初版 Linux HTTP 伺服器。Linux/musl 與 ARM 構建尚未
> 驗證；專案尚未達到正式環境就緒狀態，也沒有正式發行版本。

## 目前實作

- 使用 Linux `epoll` 事件迴圈處理非阻塞連線，並依目標架構選擇協程後端。
- 使用 llhttp 解析 HTTP/1 請求。基礎處理器支援 `/` 和 `/health` 的
  `GET`、`HEAD`；未知路徑回應 `404`，不支援的方法回應 `405`，格式錯誤的
  請求回應 `400`。
- 使用 JSON 設定監聽位址、連接埠和最大連線數。
- 構建可產生 ELF 執行檔、動態函式庫或靜態函式庫；預設執行單元測試和黑盒測試。

Lua 請求擴充、可設定路由和效能基準測試尚未實作。

## 開發路線圖

- [x] 實作 HTTP 服務核心與基本請求處理。
- [ ] 定義監聽連接埠和路由的 JSON 設定格式，並支援設定驗證。目前已驗證監聽
  位址、連接埠和最大連線數；路由設定尚未實作。
- [ ] 定義用於自訂請求處理的 Lua API。
- [ ] 發布可重現的基準測試，涵蓋吞吐量、尾延遲和記憶體用量。
- [ ] 支援 SSL/TLS 協定。
- [ ] 支援 HTTP/2 協定。
- [ ] 支援 HTTP/3 協定。
- [ ] 實作優雅關閉與設定重新載入。
- [ ] 加入指標與存取記錄。
- [ ] 加入連線資源限制與背壓處理。

## 構建與測試

構建和測試腳本使用 POSIX shell。Windows 環境請透過 MSYS2 執行。

```sh
sh scripts/make.sh
sh scripts/build.sh -j 4
sh scripts/test.sh
```

構建設定和產物選項請參閱[構建設定文件](docs/zh-HK/build-configuration.md)。
可選架構目前只是構建設定目標，不代表已驗證支援；Linux/musl 與 ARM
構建驗證仍待完成。Linux 構建運作後再考慮 Windows；macOS 不屬於目前構建階段。

## 設計目標

- **高併發：** 使用非阻塞 I/O 和輕量協程；在提供可重現基準測試前不宣稱效能結果。
- **低開銷：** 控制並測量每條連線的資源用量。
- **清晰邊界：** 分離協定處理、平台 I/O、執行時適配、JSON 設定和未來的 Lua 整合。
