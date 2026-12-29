<!-- Modified 2026-12-29: link the verified sample GDS flow and results. -->
# 開発環境とRTLシミュレーション

## 対象と前提

- 対象プロセス: IHP CMOS5L (`ihp-sg13cmos5l`)。
- 公式ベース: [TinyTapeout/ttihp-verilog-template](https://github.com/TinyTapeout/ttihp-verilog-template) のmain、コミット `3b87b05b738e62103995470f655c4d218d6407fb`。
- RTLsimにはPDKや物理設計ツールは不要です。GDS生成・precheck・ゲートレベルsimの手順と結果は [公式サンプルのGDS生成](gds-flow.md) を参照してください。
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
```

Makefileは `PWD` を参照するため、`test/` に移動して実行します。`make` の終了コードに加え、XML結果も必ず確認します。

| 出力 | 内容 |
| --- | --- |
| `test/results.xml` | テスト結果 |
| `test/tb.fst` | 信号波形 |
| `test/sim_build/rtl/` | コンパイル済みシミュレーション |

これらの生成物と `.venv/` はGit管理対象外です。

## 確認済みの結果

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

- `docs/`: 公開向けの概要、仕様、使い方、検証手順・結果。
- `my_docs/`: 個人用メモ、詳細ログ、個人環境の設定。ディレクトリ全体をGit管理対象外とします。
- 公式テンプレートの [Apache-2.0ライセンス](../LICENSE) と既存の著作権・帰属表示を保持します。
