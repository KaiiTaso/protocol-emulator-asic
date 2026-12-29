<!-- Modified 2026-12-29: link the verified sample GDS flow and results. -->
<!-- Modified 2026-12-29: add the initial host interface specification. -->
<!-- Modified 2026-12-29: link the editable draw.io block diagram. -->
# 公開ドキュメント

Tiny TapeoutのIHP CMOS5L向けプロトコルエミュレータASICプロジェクトの公開資料です。

- [回路の概要と使い方](info.md)
- [ブロック図・配線（draw.io編集用ファイル付き）](block-diagram.md)
- [ホストI²Cインターフェースとレジスタ仕様](host-interface.md)
- [開発環境とRTLシミュレーション](development.md)
- [公式サンプルのGDS生成](gds-flow.md)

現在のRTLは60 MHzのホストI²C・GPIOレジスタの初期実装です。CPU・プログラムメモリは未実装で、現回路のGDS生成はまだ行っていません。

公式テンプレートの旧加算器サンプルでは、RTLsim、GDS生成、precheck、機能ゲートsim、文書生成まで確認済みです。結果は [サンプルGDS生成](gds-flow.md) に記録しています。

個人用メモと詳細な作業ログはGit管理外の `my_docs/` に保存します。
