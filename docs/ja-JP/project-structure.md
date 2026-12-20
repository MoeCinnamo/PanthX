# プロジェクト構成

PanthX は責務ごとにディレクトリを分けます。この構成図は現在の規約と将来の
配置先の目安です。コードまたはデータを置くときにディレクトリを作成します。

```text
cmd/panthx/main.c       プロセスのエントリーポイントと依存関係の組み立て
internal/app/           アプリの CLI 解析とオーケストレーション
internal/api/           リンク可能なライブラリ用の公開 C API アダプター
internal/help/          英語のコマンドヘルプと使用方法
internal/config/        JSON 設定の解析と検証
internal/server/        起動、終了、リクエストの調整
internal/http/          HTTP プロトコル処理
internal/runtime/       コルーチンスケジューラーアダプター
internal/platform/      プラットフォームインターフェースと Linux イベント／ソケットアダプター
internal/lua/           PanthX の Lua バインディングとアダプター
internal/log/           運用ログ
include/panthx/         外部 C 利用者向け公開ヘッダー
pkg/<library>/          サードパーティの上流ソース
configs/                設定ファイル
examples/               実行可能なサンプル
scripts/tests/          ブラックボックステストの shell ランナー
tests/<module>/         C のブラックボックステストとモジュール固有のフィクスチャ
tests/help/help_test.c  CLI ブラックボックステストの例
build/                  無視対象の実行ファイルとライブラリ
build_test/             無視対象のテストバイナリ、一時ファイル、カバレッジ
docs/                   言語別ドキュメント
```

C のブラックボックステストは `tests/<module>/<module>_test.c` と命名し、
フィクスチャは各 `tests/<module>/fixtures/` に置きます。
ホワイトボックス単体テストは各パッケージの `tests/` に置きます。
`scripts/tests/` のランナーが実行ファイルを起動し、
`tests/help/help_test.c` が終了ステータス、標準出力、標準エラー出力を検証します。
シェルスクリプトは `scripts/` の下にのみ配置します。
テストコードを本番実行ファイルにリンクしてはいけません。

`internal/api/` は `include/panthx/` の公開 API を非公開のサーバーモジュールに
接続します。現在のイベント駆動サーバーは Linux のみをサポートします。
将来のプラットフォームアダプターは `internal/platform/<platform>/` に配置します。
