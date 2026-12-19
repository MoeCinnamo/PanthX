# ビルド設定

`scripts/make.sh` で英語 TUI を起動し、`scripts/make.sh --console` で英語の
コマンドラインメニューを起動します。設定は無視対象の `config.mak` に保存し、
コミットしません。`scripts/make.sh --reset` で既定値を生成できます。

メインメニューには Compression、General、保存、リセット、終了があります。
Compression サブメニューでは UPX、圧縮レベル、LZMA、Ultra-Brute を設定します。
General サブメニューでは Command help (`help_Help`) とシンボル処理を設定します。
シンボル処理では、シンボルを保持する、デバッグ情報を削除する、すべてのシンボルを
削除する、のいずれかを選びます。

既定値は `help_Help=y`、`build_Compression=n`、`build_CompressionLevel=8`、
`build_CompressionLzma=n`、`build_CompressionUltraBrute=n`、
`build_GeneralStripMode=none` です。Ultra-Brute は通常のレベル指定より優先
されます。LZMA の有効・無効は UPX に明示的に渡します。UPX がない場合、
圧縮を省略せずビルドを失敗させます。
