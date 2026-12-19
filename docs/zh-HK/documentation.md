# 文件規則

- 面向人類讀者的項目文件放在 `docs/<locale>/`，例如 `docs/zh-CN/`、
  `docs/zh-HK/`、`docs/en/` 和 `docs/ja-JP/`。
- 使用 BCP 47 語言標籤命名語言目錄，新增語言時更新 `docs/README.md`。
- 多語言文件應盡量保持內容一致。
- 目錄樹、模組分布和構建菜單等可能變化的信息寫入相應文件。
- `DECISIONS.md` 僅用英文記錄架構、工具鏈及外部依賴決策。
