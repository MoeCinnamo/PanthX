# プロジェクト構成

PanthX は責務ごとにコードを整理します。以下は現在の実装を示すもので、
Lua 統合など将来のモジュールがすでに利用可能であることを意味しません。

```text
cmd/panthx/main.c             プロセスのエントリーポイント
internal/api/api.c            公開 C API アダプター
internal/app/app.c            CLI オーケストレーション
internal/config/config.c      JSON 設定の解析と検証
internal/help/help.c          英語のコマンドヘルプ
internal/http/http.c          HTTP/1 リクエストの逐次解析
internal/server/server.c      イベントループとサーバーのライフサイクル
internal/server/listener.c    リスナー作成と接続受付
internal/server/connection.c  接続ごとのリクエストとレスポンス処理
internal/platform/linux/      Linux epoll とソケットのアダプター
internal/runtime/             アーキテクチャ別コルーチンアダプター
include/panthx/server.h       公開 C API
pkg/<library>/                固定したサードパーティ上流ソース
scripts/                      ビルド、設定、テスト用 shell スクリプト
scripts/tests/                ブラックボックステストランナー
tests/<module>/               C ブラックボックステストとフィクスチャ
build/                        無視対象の実行ファイルとライブラリ
build_test/                   無視対象のテストバイナリとカバレッジ
docs/<locale>/                人間向けのローカライズ文書
```

非公開ヘッダーとホワイトボックステストは所有するパッケージ内に置きます。
たとえば `internal/server/server_internal.h` は server パッケージ内でのみ使用し、
`internal/config/tests/` には設定の単体テストを置きます。C のブラックボックス
テストは `tests/<module>/<module>_test.c` と命名し、対応する
`tests/<module>/fixtures/` にフィクスチャを置きます。shell スクリプトは
`scripts/` 以下にのみ配置し、テストコードを本番成果物にリンクしません。

`internal/` は PanthX の非公開実装、`pkg/` はサードパーティ上流ソース用であり、
PanthX の公開 API ではありません。現在のサーバーは Linux のイベントおよび
ソケットアダプターを使用します。Lua バインディングと設定可能なルートは未実装です。
