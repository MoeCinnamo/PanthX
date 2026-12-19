# プロジェクト構成

PanthX は責務ごとにディレクトリを分けます。この構成図は現在の規約と将来の
配置先の目安です。コードまたはデータを置くときにディレクトリを作成します。

```text
cmd/panthx/main.c       プロセスのエントリーポイントと依存関係の組み立て
internal/app/           アプリの CLI 解析とオーケストレーション
internal/help/          英語のコマンドヘルプと使用方法
internal/config/        JSON 設定の解析と検証
internal/server/        起動、終了、リクエストの調整
internal/http/          HTTP プロトコル処理
internal/net/            ソケットと接続管理
internal/event/         イベントディスパッチ
internal/lua/           PanthX の Lua バインディングとアダプター
internal/log/           運用ログ
internal/platform/      プラットフォーム固有のアダプター
pkg/<library>/          サードパーティの上流ソース
configs/                設定ファイル
examples/               実行可能なサンプル
scripts/tests/          ブラックボックステストの shell ランナー
tests/                  ビルドした実行ファイルを検証する C のブラックボックステスト
tests/fixtures/         ブラックボックステストの入力と期待出力
docs/                   言語別ドキュメント
```

ホワイトボックス単体テストは各パッケージの `tests/` に置きます。
`scripts/tests/` のランナーがビルドした実行ファイルを起動し、
`tests/help_test.c` が終了ステータス、標準出力、標準エラー出力を検証します。
シェルスクリプトは `scripts/` の下にのみ配置します。
テストコードを本番実行ファイルにリンクしてはいけません。
