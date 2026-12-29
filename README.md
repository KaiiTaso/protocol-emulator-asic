<!-- Modified 2026-12-30: replace template instructions with project documentation; original template attribution is retained below. -->
# Protocol Emulator ASIC

Tiny TapeoutのIHP CMOS5L向けプロトコルエミュレータASICを開発するプロジェクトです。

現在は60 MHzを目標とするホストI²C、GPIO、送受信各64バイトのメールボックスを実装しています。CPU・命令メモリ・外部プロトコル実行機能はまだありません。通常のTX_COMMITは将来のエンジン待ちとなり、診断用LOOPBACKでは内部コピーと受信結果の読出しを確認できます。

## ドキュメント

- [資料一覧](docs/README.md)
- [回路の概要・使い方](docs/info.md)
- [ホストI²C・レジスタ・メールボックス仕様](docs/host-interface.md)
- [ブロック図・配線とdraw.io編集用ファイル](docs/block-diagram.md)
- [環境準備・RTLシミュレーション](docs/development.md)
- [GDS生成・面積・検証結果](docs/gds-flow.md)

## RTLとテスト

SystemVerilogを使用し、TOP `tt_um_protocol_emulator` の直下にI²C、GPIOレジスタ、メールボックスを置く2階層構成です。ソース一覧は `info.yaml` の `project.source_files` と `test/Makefile` の `PROJECT_SOURCES` に記載しています。

仮想環境を作成し、依存を導入してから実行します。

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r test/requirements.txt
cd test
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
make -B -f Makefile.mailbox SIM=icarus
python -m cocotb_tools.check_results mailbox-results.xml
```

RTLsimはI²C結合6件・メールボックス単体4件の合計10件を検証しています。GDSと物理検証の対象コミット・使用PDK・実測結果は上記のGDS文書を参照してください。

## 開発と公開範囲

開発は `dev`、確認済みの変更はレビュー後にリポジトリ所有者が `main` へ取り込みます。`docs/` は公開仕様と検証結果、`my_docs/` はGit対象外の個人用メモ・詳細ログです。

## ライセンスと元プロジェクト

[TinyTapeout/ttihp-verilog-template](https://github.com/TinyTapeout/ttihp-verilog-template) をベースに開発しています。ライセンスは [Apache License 2.0](LICENSE) です。公式テンプレート由来の著作権・SPDX等の帰属表示を保持し、変更したファイルには変更の注記を付けています。

Tiny Tapeoutについては [公式サイト](https://tinytapeout.com/) を参照してください。
