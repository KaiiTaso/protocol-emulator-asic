<!-- Modified 2026-12-29: link the verified sample GDS flow and results. -->
<!-- Modified 2026-12-29: add the initial host interface specification. -->
<!-- Modified 2026-12-29: link the editable draw.io block diagram. -->
<!-- Modified 2026-12-30: document mailbox revision 2 and pending physical evaluation. -->
# 公開ドキュメント

Tiny TapeoutのIHP CMOS5L向けプロトコルエミュレータASICプロジェクトの公開資料です。

- [回路の概要と使い方](info.md)
- [ブロック図・配線（draw.io編集用ファイル付き）](block-diagram.md)
- [ホストI²Cインターフェースとレジスタ仕様](host-interface.md)
- [開発環境とRTLシミュレーション](development.md)
- [GDS生成・検証状況と旧サンプルの結果](gds-flow.md)

現在のRTLは60 MHzを目標とするホストI²C・GPIO・送受信各64バイトのメールボックスです。BUSY・DONE・ERROR、原因別エラー、診断用LOOPBACKを実装しています。RTLsimは結合6件・単体4件の合計10件に合格しています。

CPU・プログラムメモリ・外部プロトコル実行機能は未実装です。現回路のGDS評価は対象コミット `90f6c66` で依頼済みで、面積・STA・precheck・ゲートsimの結果は確認待ちです。

公式テンプレートの旧加算器サンプルでは、RTLsim、GDS生成、precheck、機能ゲートsim、文書生成まで確認済みです。結果は [サンプルGDS生成](gds-flow.md) に記録しています。

個人用メモと詳細な作業ログはGit管理外の `my_docs/` に保存します。
