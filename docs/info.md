<!-- Modified 2026-12-29: document the current sample circuit and public usage. -->
<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

Tiny TapeoutのIHP CMOS5L向けプロトコルエミュレータASICを開発するプロジェクトです。現在は開発環境の準備段階で、公式テンプレートの加算器サンプル `tt_um_example` を維持しています。プロトコルエミュレータ本体は今後実装します。

現在のサンプルは8ビットの組み合わせ回路です。

- `ui_in[7:0]` と `uio_in[7:0]` を加算し、下位8ビットを `uo_out[7:0]` に出力します。
- `uio_out` と `uio_oe` は0です。双方向端子は入力として扱います。
- このサンプルでは `clk`、`rst_n`、`ena` は加算処理に使いません。

## How to test

RTLシミュレーションで入力20と30を与え、出力50を確認します。仮想環境で公式のPython依存を導入した後、`test/` で次を実行します。

```bash
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
```

確認済みの結果はPASS 1件、失敗・エラー0件です。詳しいセットアップと波形表示は [開発環境とRTLシミュレーション](development.md) を参照してください。

## External hardware

現在のRTLシミュレーションに外部ハードウェアは不要です。プロトコルエミュレータ用の外部回路やホスト接続は、今後の仕様策定で定義します。
