<!-- Modified 2026-12-29: link the verified sample GDS flow and results. -->
<!-- Modified 2026-12-29: document the host I2C prototype RTL simulation. -->
<!-- Modified 2026-12-29: use SystemVerilog RTL and testbench. -->
<!-- Modified 2026-12-30: add mailbox unit tests and current verification status. -->
# 開発環境とRTLシミュレーション

## 対象と前提

- 対象プロセス: IHP CMOS5L (`ihp-sg13cmos5l`)。
- 現在の回路: [60 MHz目標のホストI²C・GPIO・64バイトTX/RX](host-interface.md)。CPU・プログラムメモリは未実装です。
- RTLとHDLテストベンチはSystemVerilog（`.sv`）。TOPは `tt_um_protocol_emulator` です。
- 公式ベース: [TinyTapeout/ttihp-verilog-template](https://github.com/TinyTapeout/ttihp-verilog-template) のmain、コミット `3b87b05b738e62103995470f655c4d218d6407fb`。
- RTLsimにはPDKや物理設計ツールは不要です。GDS生成・precheck・ゲートレベルsimの手順と確認状況は [GDS生成](gds-flow.md) を参照してください。
- 以下のコマンドは、特記がなければリポジトリのルートで実行します。

## 必要なツール

Python 3とvenv、Git、GNU make、Icarus Verilog (`iverilog` / `vvp`) を使用します。GUIで波形を表示する場合はGTKWaveも使用します。

Ubuntuでの導入例:

```bash
sudo apt-get update
sudo apt-get install -y git make iverilog gtkwave python3-venv
```

## Python依存の導入

Python依存はプロジェクト専用の仮想環境にインストールします。

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r test/requirements.txt
python -m pip check
```

公式の依存指定は `pytest==8.4.2`、`cocotb==2.1.0` です。

## RTLsimの実行

```bash
source .venv/bin/activate
cd test
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
make -B -f Makefile.mailbox SIM=icarus
python -m cocotb_tools.check_results mailbox-results.xml
```

Makefileは `PWD` を参照するため、`test/` に移動して実行します。`make` の終了コードに加え、XML結果も必ず確認します。

| 出力 | 内容 |
| --- | --- |
| `test/results.xml` | テスト結果 |
| `test/tb.fst` | 信号波形 |
| `test/sim_build/rtl/` | コンパイル済みシミュレーション |
| `test/mailbox-results.xml` | メールボックス単体テスト結果 |
| `test/host_mailbox.fst` | 単体テストの波形 |
| `test/sim_build/mailbox/` | 単体テストのコンパイル済みシミュレーション |

これらの生成物と `.venv/` はGit管理対象外です。

## 現在のRTLsim結果（2026-12-29）

- Python 3.12.12、Icarus Verilog 12.0、cocotb 2.1.0。
- I²C経由の結合6件、模擬エンジンを使う単体4件、**合計PASS 10件、FAIL 0件、ERROR 0件、SKIP 0件**。
- 100/400 kHzのI²Cレジスタ読書き、repeated START、連続アクセス、GPIO、誤アドレス、転送中リセット、非選択時の解放等を確認。
- 64バイトのデータ一致、BUSY中の保護、RX_ACK、長さ境界、受信あふれ、同時完了、エラーのW1Cと新規イベント優先も確認。
- 単体TBは `host_mailbox` の実ポートへ模擬エンジンを接続します。CPUを実装・検証したことを示すテストではありません。
- FST波形を生成。今回の新しい波形のGUI表示は未確認です。
- [GitHub上のRTLテスト](https://github.com/KaiiTaso/protocol-emulator-asic/actions/runs/52541202503) でも同じ10件の合格を確認しています。対象コミットは `90f6c66cfb6bf2bb0d775ef858ad67062a0aaf76`。
- このコミットのGDS・STA・precheck・機能ゲートsimは結果確認待ちです。

## 初期の公式加算器サンプルの結果（履歴）

- Python 3.12.3、GNU make 4.3、Icarus Verilog 12.0、cocotb 2.1.0で公式サンプルを検証しました。
- `test.test_project`: **PASS 1件、FAIL 0件、SKIP 0件**。
- `check_results` は終了コード0。XMLの失敗・エラーは0件です。
- シミュレーション時間は100 us。入力20と30に対する出力50を確認しています。
- FST波形の生成とGTKWaveによるGUI表示を確認済みです。
- この結果はサンプル1件の確認であり、加算器の網羅検証やプロトコルエミュレータの機能検証を示すものではありません。

## 波形の表示

リポジトリのルートで実行します。

```bash
gtkwave test/tb.fst test/tb.gtkw
```

SSH経由で表示する場合は、接続元でGUIを表示できる環境と接続先のX11転送設定が必要です。WindowsのWSLから `ssh -X` で接続する方法で表示を確認しています。

```bash
ssh -X your-ssh-host
```

`your-ssh-host` は自分のSSH接続先に置き換えます。接続先でリポジトリへ移動し、同じGTKWaveコマンドを実行します。`DISPLAY` はSSHが自動設定します。

## 文書とライセンス

- `docs` ワークフローは日本語PDF用に `fonts-noto-cjk` を導入し、生成PDFへのCJKフォント埋込みを検査します。ジョブの成功だけでなく、生成PDFの表示も確認します。
- `docs/`: 公開向けの概要、仕様、使い方、検証手順・結果。
- `my_docs/`: 個人用メモ、詳細ログ、個人環境の設定。ディレクトリ全体をGit管理対象外とします。
- 公式テンプレートの [Apache-2.0ライセンス](../LICENSE) と既存の著作権・帰属表示を保持します。
