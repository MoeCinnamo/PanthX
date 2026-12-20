# ビルド設定

`scripts/make.sh` で英語 TUI を起動し、`scripts/make.sh --console` で英語の
コマンドラインメニューを起動します。設定は無視対象の `config.mak` に保存し、
コミットしません。`scripts/make.sh --reset` で既定値を生成できます。

メインメニューは General、Compression、保存、リセット、終了の順です。General の
最初の Build System では `PATH` 内のコンパイラを検出して選択するか、絶対パスまたは
リポジトリルートからの相対パスを入力できます。次に Build Architecture で
`x86_64`、`i386`、`i486`、`i586`、`i686` または ARM を選びます。ARM を選ぶと
`armv7`、`aarch64`、`armsf`（soft-float ABI）、`armhf`（hard-float ABI）の選択項目が
追加されます。General では Command help (`help_Help`) とシンボル処理も設定できます。
シンボル処理では、シンボルを保持する、デバッグ情報を削除する、すべてのシンボルを
削除する、のいずれかを選びます。

TUI では自動検出または一覧のコンパイラーを選ぶと General に戻ります。
有効なコンパイラーパスを入力した場合も同様です。パスが無効または空の場合は
Build System 画面に留まります。

このビルド段階の対象は Linux のみです。Linux/musl と ARM のビルドは未検証のため、
選択可能なアーキテクチャは検証済みサポートを示すものではありません。
macOS と Windows は今後の対象です。
`scripts/build.sh --kind elf|shared|static` で成果物を選択できます。既定の実行ファイルは
`build/panthx.elf`、リンク用ライブラリは `build/libpanthx.so` と
`build/libpanthx.a` です。ライブラリ API は `include/panthx/server.h` にあります。
クロスアーキテクチャビルドには対応するクロスコンパイラが必要です。テストは既定で実行されるため、
対象をビルドホスト上で実行できない場合に限り `--no-tests` を指定します。

初回の llhttp ビルドでは、固定サブモジュール内の Node.js/npm 依存関係が必要です。
`pkg/llhttp` で `npm ci --ignore-scripts` を実行してください。生成ファイルは上流の無視対象
ビルドディレクトリに保持します。

既定値は `build_SystemCompiler=auto`、`build_Architecture=x86_64`、
`build_ArmModel=armv7`、`help_Help=y`、`build_Compression=n`、`build_CompressionLevel=8`、
`build_CompressionLzma=n`、`build_CompressionUltraBrute=n`、
`build_GeneralStripMode=none` です。Ultra-Brute は通常のレベル指定より優先
されます。LZMA の有効・無効は UPX に明示的に渡します。UPX がない場合、
圧縮を省略せずビルドを失敗させます。テスト成果物は無視対象の `build_test/` に保存
します。`scripts/test.sh --coverage` はカバレッジ計測付きでビルドしてテストを実行し、
合格後に `gcov` レポートを `build_test/coverage/` へ生成します。
