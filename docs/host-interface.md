# ホストI²Cインターフェース（初期実装）

60 MHzのシステムクロックで動く、SystemVerilogによるI²CターゲットとGPIOレジスタの初期実装です。CPU、プログラムメモリ、命令実行機能はまだありません。レジスタマップとI²Cアドレスは暫定です。

## クロックと端子

[公式コンペFAQ](https://blog.janestreet.com/protocol-emulator-asic-competition/)では、デジタル端子は入力8本・出力8本・双方向8本、別途クロックとリセットです。デモボードからの60 MHzクロック供給も案内されています。これを設計目標とし、`info.yaml` の `clock_hz` は60000000、`src/config.json` の `CLOCK_PERIOD` は16.666666 nsに設定します。配置配線後のタイミング確認は未実施です。

| 端子 | 役割 |
| --- | --- |
| `clk` | 60 MHzのシステムクロック |
| `rst_n` | Lowでリセット |
| `ui[0]` | `host_i2c_scl`：ホストI²CのSCL入力 |
| `uio[0]` | `host_i2c_sda`：ホストI²CのSDA、オープンドレイン |
| `ui[7:1]` | 汎用入力7本 |
| `uo[7:0]` | 汎用出力8本 |
| `uio[7:1]` | 汎用双方向7本 |

I²C使用後に残る端子は入力7本・出力8本・双方向7本です。SCLは入力専用で、このターゲットはclock stretchingを行いません。SCL/SDAには外付けプルアップが必要です。SDAは0を駆動するか解放するかの2通りで、1を駆動しません。

Tiny TapeoutのTOPポートは `ui_in`・`uio_in` 等の標準名を維持します。TOP内部の信号とI²Cサブモジュールの入力名を `host_i2c_scl`・`host_i2c_sda` に揃え、SDAのLow駆動要求を `host_i2c_sda_drive_low` とします。

## モジュール構成

[draw.ioのブロック図・配線](block-diagram.md) に、信号の方向・ビット幅とI/O・リセットの詳細を示します。

```text
tt_um_protocol_emulator                 src/tt_um_protocol_emulator.sv
  ├─ u_host: i2c_register_target         src/i2c_register_target.sv
  └─ u_registers: host_registers         src/host_registers.sv
```

TOPとサブモジュールの2階層です。各モジュールとファイルの名前を揃え、`logic`・`always_ff`・`always_comb`・列挙型の状態を使用します。TOPは端子接続とリセットの同期解除、`u_host` はI²Cの状態機械、`u_registers` はレジスタとGPIOを担当します。SCLを内部クロックとして使わず、SCL/SDAを2段同期してシステムクロックで処理します。汎用入力にも2段同期を行います。

## I²Cアクセス

- 7ビットアドレス: **`0x42`**。アドレスバイトはwrite=`0x84`、read=`0x85`。
- 8ビットのレジスタアドレス、8ビットのデータ。MSBから転送します。
- 書込み: `START → 0x84 → レジスタアドレス → データ… → STOP`。
- 読出し: `START → 0x84 → レジスタアドレス → repeated START → 0x85 → データ… → NACK → STOP`。
- アドレス設定と読出しの間にSTOPを挟む方式にも対応します。
- データ書込み、または読出しの9ビット目のACK/NACKを受けるたびにアドレスを加算します。`0xFF` の次は `0x00` です。
- 読出しを継続するバイトにはホストがACK、最後のバイトにはNACKを返します。
- 別デバイスのアドレスにはNACK。未定義レジスタは0を読み出し、書込みを無視します。RO/未定義レジスタへのアクセスにもデバイスとしてACKを返します。
- データは8ビットを受信し終えた時点で書き込みます。ACK前でも完了した書込みは巻き戻しません。途中までのバイトはSTOP/repeated STARTで破棄します。
- 読出し値はバイトごとに取得します。複数レジスタを一括して同時点の値に固定する機能はありません。

100 kHzと400 kHzのピンレベル試験を行っています。これは初期の機能確認であり、実機での電気特性・規格全項目の適合確認ではありません。10ビットアドレス、general call、グリッチ除去フィルタ、SMBusタイムアウトは未対応です。

## レジスタマップ

| Address | 名前 | 属性 | リセット値 | 内容 |
| --- | --- | --- | --- | --- |
| `0x00` | DEVICE_ID | RO | `0x50` | プロジェクト内の識別値。割り当て済みベンダIDではない |
| `0x01` | VERSION | RO | `0x01` | レジスタ仕様の版 |
| `0x02` | CONTROL | RW | `0x00` | bit 0: GPIO_ENABLE。bit 7:1は0を読み出す |
| `0x03` | STATUS | RO | `0x01` | bit 0: ホスト回路READY、bit 1: GPIO_ENABLE。CPU状態ではない |
| `0x04` | GPIO_OUT | RW | `0x00` | `uo[7:0]` の出力設定値 |
| `0x05` | GPIO_IN | RO | 入力に追従 | bit 7:1に `ui[7:1]`、bit 0は0 |
| `0x06` | UIO_OUT | RW | `0x00` | bit 7:1に `uio[7:1]` の出力設定値、bit 0は0 |
| `0x07` | UIO_OE | RW | `0x00` | bit 7:1で出力許可（1=出力、0=入力）、bit 0は0 |
| `0x08` | UIO_IN | RO | 入力に追従 | bit 7:1に実際の `uio[7:1]`、bit 0は0 |
| `0x09` | SCRATCH | RW | `0x00` | 読書き確認用の8ビットレジスタ |

入力レジスタの同期段はリセットで0になり、解除後に外部入力へ追従します。

GPIO_ENABLE=0では `uo` は0、`uio[7:1]` は入力となります。設定レジスタの値は保持します。GPIO_ENABLE=1で設定値を出力します。SDAの出力許可はI²C回路だけが制御し、GPIOレジスタから変更できません。

リセット中・`ena=0` では、`uo` は0、すべての `uio` は解放します。`ena=0` は内部もリセットし、再選択時は初期値へ戻ります。SCLが停止したときの転送タイムアウトはなく、途中でホストが処理を中断する場合はSTOPまたはリセットで復帰させます。

## RTLシミュレーション

```bash
source .venv/bin/activate
cd test
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
```

`test/tb.sv` はSDAを双方のLow駆動とプルアップで解決し、`test/test.py` は外部端子のみからI²Cを操作します。60 MHz相当のクロック周期は16.666666 ns、シミュレーション精度は1 fsです。

ソース一覧は `info.yaml` の `project.source_files` と `test/Makefile` の `PROJECT_SOURCES` です。cocotbの `TOPLEVEL_LANG=verilog` はSystemVerilogも含む言語分類であり、Icarusは `-g2012` でコンパイルします。

2026-12-29のRTLsimは **4 tests / 0 failures / 0 errors / 0 skipped**。検証対象はリセット値、RW/ROレジスタ、アドレス不一致、100/400 kHz通信、連続アクセス、repeated START、最終NACK、アドレス折返し、入力同期、GPIO許可、未完了バイトの破棄、転送中リセット、非選択時の解放、固定seedのGPIOパターンです。

この初期実装のGDS・STA・ゲートsimは未実施です。[旧加算器サンプルのGDS結果](gds-flow.md)とは区別してください。
