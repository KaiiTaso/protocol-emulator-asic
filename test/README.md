<!-- Modified 2026-12-30: document integration and engine-facing mailbox tests. -->
# RTLとメールボックスのテスト

公式Tiny Tapeoutテンプレートのcocotb / Icarus Verilog構成を利用しています。DUTはSystemVerilogの `tt_um_protocol_emulator` です。仕様は [ホストインターフェース](../docs/host-interface.md)、環境構築は [開発手順](../docs/development.md) を参照してください。

## テスト構成

| 種類 | HDLテストベンチ | Python | 内容 |
| --- | --- | --- | --- |
| 結合 | [tb.sv](tb.sv) | [test.py](test.py) | 外部端子からI²Cを操作し、GPIO・64バイトTX/RX・状態・エラーを検証 |
| 単体 | [host_mailbox_tb.sv](host_mailbox_tb.sv) | [test_mailbox.py](test_mailbox.py) | 実際のエンジン用ポートへ模擬エンジンを接続し、完了・受信・異常を検証 |

結合テストは6件、単体テストは4件です。単体の模擬エンジンを、CPUの実装や外部プロトコルの検証と扱わないでください。内部レジスタのforceによる通信の代用はしていません。

`tb.sv` はSDAの双方のLow駆動とプルアップを解決します。システムクロックは60 MHz相当、ホストI²Cは100/400 kHzで検証します。

## 実行

プロジェクトのPython仮想環境を有効にし、`test/` で実行します。

```bash
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
make -B -f Makefile.mailbox SIM=icarus
python -m cocotb_tools.check_results mailbox-results.xml
```

結果は `results.xml` と `mailbox-results.xml`、波形は `tb.fst` と `host_mailbox.fst` です。XMLの失敗・エラーまで確認します。

RTLの追加・改名時は [Makefile](Makefile) の `PROJECT_SOURCES` と `info.yaml` の `source_files` を揃えます。単体のコンパイル対象は [Makefile.mailbox](Makefile.mailbox) に定義しています。cocotbの言語分類 `verilog` はSystemVerilogも含み、Icarusは `-g2012` でコンパイルします。

## 波形

```bash
gtkwave tb.fst tb.gtkw
gtkwave host_mailbox.fst
```

結合テストでVCDが必要な場合は `tb.sv` の出力先を `tb.vcd` に変更し、`make -B FST=` を使います。

## 機能ゲートsim

現在のRTLから生成したネットリストと対応PDKが必要です。旧加算器のネットリストは使えません。生成物を `gate_level_netlist.v` に用意し、必要なPDK環境変数を設定して実行します。

```bash
make -B GATES=yes
python -m cocotb_tools.check_results results.xml
```

ゲートsimはTOPの結合テストが対象です。`Makefile.mailbox` はRTL単体テスト用です。現在の物理検証・ゲートsimの確認状況は [GDS文書](../docs/gds-flow.md) を参照してください。
