<!-- Modified 2026-12-29: document the current sample circuit and public usage. -->
<!-- Modified 2026-12-29: describe the initial 60 MHz host I2C register interface. -->
<!-- Modified 2026-12-29: rename the SystemVerilog TOP to tt_um_protocol_emulator. -->
<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

Tiny TapeoutのIHP CMOS5L向けプロトコルエミュレータASICを開発するプロジェクトです。現在は60 MHzのシステムクロックを前提に、ホストI²C通信とGPIOレジスタを実装した段階です。CPU・プログラムメモリ・プロトコル実行エンジンは未実装です。

SystemVerilogのTOPは `tt_um_protocol_emulator`（`src/tt_um_protocol_emulator.sv`）、その直下にI²Cターゲットとレジスタ回路を置く2階層です。モジュール名とファイル名を一致させます。

- `ui[0]` が `host_i2c_scl`、`uio[0]` がオープンドレインの `host_i2c_sda` です。7ビットI²Cアドレスは `0x42` です。
- 残りは入力7本・出力8本・双方向7本。I²CでGPIOの値・方向・出力許可を設定できます。
- `rst_n=0` または `ena=0` で出力を安全な初期状態へ戻します。
- レジスタとアクセス方法は [ホストインターフェース仕様](host-interface.md) を参照してください。

## How to test

仮想環境でPython依存を導入した後、`test/` で次を実行します。外部ホストを模擬し、I²Cレジスタの読書き・GPIO・リセットを確認します。

```bash
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
```

確認済みの結果はPASS 4件、失敗・エラー0件です。詳しいセットアップと波形表示は [開発環境とRTLシミュレーション](development.md) を参照してください。旧加算器サンプルで確認したGDS結果は現回路の物理検証結果ではありません。

## External hardware

RTLシミュレーションに外部ハードウェアは不要です。実機では60 MHzのクロック、I²Cコントローラ、SCL/SDAの外付けプルアップが必要です。GPIO出力を有効にする前に、接続先との出力競合がないことを確認してください。
