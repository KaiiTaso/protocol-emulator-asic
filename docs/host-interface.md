<!-- Modified 2026-12-30: document mailbox revision 2 and verified RTL tests; physical results remain pending. -->
# ホストI²Cインターフェース（初期実装）

60 MHzを目標とする、SystemVerilogによるI²Cターゲット、GPIOレジスタ、送受信各64バイトのメールボックスです。CPU、プログラムメモリ、命令実行機能はまだありません。レジスタマップとI²Cアドレスは暫定です。

## クロックと端子

[公式コンペFAQ](https://blog.janestreet.com/protocol-emulator-asic-competition/)では、デジタル端子は入力8本・出力8本・双方向8本、別途クロックとリセットです。デモボードからの60 MHzクロック供給も案内されています。これを設計目標とし、`info.yaml` の `clock_hz` は60000000、`src/config.json` の `CLOCK_PERIOD` は16.666666 nsに設定します。配置配線後のタイミング・面積の結果は確認待ちです。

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
  ├─ u_registers: host_registers         src/host_registers.sv
  └─ u_mailbox: host_mailbox             src/host_mailbox.sv
```

TOPとサブモジュールの2階層です。各モジュールとファイルの名前を揃え、`logic`・`always_ff`・`always_comb`・列挙型の状態を使用します。TOPは端子接続とリセットの同期解除、`u_host` はI²Cの状態機械、`u_registers` はGPIOと共通STATUS、`u_mailbox` は送受信メモリと転送制御を担当します。TOPは共有レジスタバスを分配し、読出し値を選択します。SCLを内部クロックとして使わず、SCL/SDAを2段同期してシステムクロックで処理します。汎用入力にも2段同期を行います。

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
| `0x01` | VERSION | RO | `0x02` | レジスタ仕様の版 |
| `0x02` | CONTROL | RW | `0x00` | bit 0: GPIO_ENABLE。bit 7:1は0を読み出す |
| `0x03` | STATUS | RO | `0x21` | ホスト・GPIO・メールボックス状態。ビット定義は下記 |
| `0x04` | GPIO_OUT | RW | `0x00` | `uo[7:0]` の出力設定値 |
| `0x05` | GPIO_IN | RO | 入力に追従 | bit 7:1に `ui[7:1]`、bit 0は0 |
| `0x06` | UIO_OUT | RW | `0x00` | bit 7:1に `uio[7:1]` の出力設定値、bit 0は0 |
| `0x07` | UIO_OE | RW | `0x00` | bit 7:1で出力許可（1=出力、0=入力）、bit 0は0 |
| `0x08` | UIO_IN | RO | 入力に追従 | bit 7:1に実際の `uio[7:1]`、bit 0は0 |
| `0x09` | SCRATCH | RW | `0x00` | 読書き確認用の8ビットレジスタ |
| `0x0A` | TX_LEN | RW | `0x00` | 送信長0〜64。開始には1〜64が必要 |
| `0x0B` | RX_LEN | RO | `0x00` | 公開された受信長0〜64 |
| `0x0C` | COMMAND | WO | 読出し0 | 単一の操作を指定 |
| `0x0D` | ERROR_FLAGS | W1C | `0x00` | 原因別エラー。1を書いたビットを解除 |
| `0x0E` | BUFFER_SIZE | RO | `0x40` | 各バッファ64バイト |
| `0x0F` | MAILBOX_STATUS | RO | `0x08` | STATUSのbit 7:2をbit 5:0に詰めた値 |
| `0x40`〜`0x7F` | TX_DATA[0:63] | RW | 読出し0 | BUSY中の書込みは禁止 |
| `0x80`〜`0xBF` | RX_DATA[0:63] | RO | 読出し0 | RX_VALID後に公開、RX_ACKまで保持 |


入力レジスタの同期段はリセットで0になり、解除後に外部入力へ追従します。

GPIO_ENABLE=0では `uo` は0、`uio[7:1]` は入力となります。設定レジスタの値は保持します。GPIO_ENABLE=1で設定値を出力します。SDAの出力許可はI²C回路だけが制御し、GPIOレジスタから変更できません。

リセット中・`ena=0` では、`uo` は0、すべての `uio` は解放します。`ena=0` は内部もリセットし、再選択時は初期値へ戻ります。SCLが停止したときの転送タイムアウトはなく、途中でホストが処理を中断する場合はSTOPまたはリセットで復帰させます。

## メールボックスの状態と操作

STATUSのbit 0はHOST_READY、bit 1はGPIO_ENABLEです。bit 7:2を次に示します。

| bit | 名前 | 意味 |
| --- | --- | --- |
| 2 | BUSY | 要求を引渡し済み、または診断コピー実行中。I²CバスのBUSYではない |
| 3 | DONE | 正常完了でset。新規開始・CLEAR_DONE・実行異常・ABORT・resetでclear |
| 4 | ERROR | ERROR_FLAGSのいずれかが1 |
| 5 | TX_READY | TXを書き換えられる状態（!BUSY）。開始可否とは別 |
| 6 | RX_VALID | RX_LENバイトの読出しが可能 |
| 7 | LOOPBACK_ACTIVE | 診断コピー実行中 |

COMMANDは次の値のいずれか一つを書きます。操作のOR指定はできません。

| 値 | 操作 | 内容 |
| --- | --- | --- |
| `0x00` | NOP | 何もしない |
| `0x01` | TX_COMMIT | TXを将来の実行エンジンに引き渡す |
| `0x02` | RX_ACK | 読出し完了を通知し、RX_VALID・RX_LEN・RX有効マスクを解除 |
| `0x04` | ABORT | BUSYなら中断し、処理中のTX/RXを無効化。ABORTEDを記録 |
| `0x08` | CLEAR_DONE | DONEのみ解除 |
| `0x10` | LOOPBACK | 診断用にTXからRXへ1バイト/clkでコピーする |

現TOPにはCPUがなく、エンジン入力は非アクティブへ接続しています。通常のTX_COMMITはBUSYのまま待ち、ABORTまたはresetで終了します。LOOPBACKは実際にDONE/RX_VALIDまで動作しますが、外部プロトコルを実行する機能ではありません。両メモリを動作させ、GDSの面積評価対象に含めるための診断機能です。面積の実測値は別途確認します。

開始条件はBUSY=0、RX_VALID=0、ERROR_FLAGS=0、TX_LENが1〜64、指定範囲の全TXバイトが書込み済みであることです。BUSY中のTX_LEN/TX_DATA書込みは無視してBUSY_ACCESSを記録します。TX_READY=1でも未読RXまたは未解除ERRORがあれば開始できません。

RXはバイトごとのFIFOではなく、1要求分の結果をまとめて公開するメールボックスです。I²Cで最後まで読んでも自動解放せず、ホストがRX_ACKを書きます。RX_ACKはDONEを消しません。未読RXがある間の次要求は拒否し、結果を上書きしません。正常完了・実行異常・ABORT後はTXの有効性と長さを解除するため、次要求ではデータと長さを再設定します。

メモリ本体1024ビットはリセットせず、TX/RX各64ビットの有効マスクと状態をリセットします。未有効データは0として読み出し、未初期化の値をホストやエンジンへ渡しません。RXの公開前やRX_LENより後の領域も0です。これらの有効マスク等の管理ビットはデータ容量とは別に存在します。

## エラー原因

ERROR_FLAGSは読出しで消えず、1を書いた原因だけを解除します。同じクロックで新しいエラーが発生した場合はsetを優先します。ホストの誤アクセスによるERRORは実行中も記録され、正常完了時にDONEとERRORが同時に1になる場合があります。

| bit / 値 | 名前 | 原因 |
| --- | --- | --- |
| 0 / `0x01` | BAD_LENGTH | TX_LENが64超、開始長0、エンジンの受信長が64超 |
| 1 / `0x02` | TX_UNDERRUN | 指定長のTXバイトが揃っていない |
| 2 / `0x04` | RX_OVERRUN | 未読RXへの上書き・次要求等を試みた |
| 3 / `0x08` | BUSY_ACCESS | BUSY中のTX更新・再開始 |
| 4 / `0x10` | BAD_COMMAND | 未定義値・複数操作の指定 |
| 5 / `0x20` | ENGINE_FAULT | エンジンの状態に合わない通知等 |
| 6 / `0x40` | RX_INCOMPLETE | エンジン完了通知時に受信データが不足 |
| 7 / `0x80` | ABORTED | BUSY中のホストによる中断 |

将来のエンジンはstart/abort、TX読出し、RX書込み・ready、done/受信長/error flagsで接続します。受信の最終バイトとdoneは同時通知可能です。エンジン異常時はBUSYを解除し処理中データを無効にします。CPU固有の命令例外はまだ実装していません。

## 診断ループバックの使い方

1. 前回のRXがあればCOMMAND=`0x02`で解放し、必要なERROR_FLAGSをW1Cで解除します。
2. `TX_DATA[0]`から送信データを書き、TX_LENに1〜64を設定します。
3. COMMANDに`0x10`を書きます。
4. STATUSでBUSY=0、DONE=1、ERROR=0を確認します。短い診断処理なので、I²CからBUSY=1を観測できるとは限りません。
5. RX_LENとRX_DATAを読み、COMMAND=`0x02`で読出し完了を通知します。必要に応じて`0x08`でDONEを解除します。

ホストI²Cの400 kHzではACKを含む1バイトに9クロックが必要で、64バイトの転送はアドレス等を除いて約1.44 msです。バッファは短いバーストと応答遅延を吸収するもので、平均帯域を増やすものではありません。

## RTLシミュレーション

```bash
source .venv/bin/activate
cd test
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
make -B -f Makefile.mailbox SIM=icarus
python -m cocotb_tools.check_results mailbox-results.xml
```

`test/tb.sv` はSDAを双方のLow駆動とプルアップで解決し、`test/test.py` は外部端子のみからI²Cを操作します。60 MHz相当のクロック周期は16.666666 ns、シミュレーション精度は1 fsです。

ソース一覧は `info.yaml` の `project.source_files` と `test/Makefile` の `PROJECT_SOURCES` です。cocotbの `TOPLEVEL_LANG=verilog` はSystemVerilogも含む言語分類であり、Icarusは `-g2012` でコンパイルします。

2026-12-29のRTLsimは結合6件・単体4件の **合計10 tests / 0 failures / 0 errors / 0 skipped**。検証対象はリセット値、RW/ROレジスタ、アドレス不一致、100/400 kHz通信、連続アクセス、repeated START、最終NACK、アドレス折返し、入力同期、GPIO許可、未完了バイトの破棄、転送中リセット、非選択時の解放、固定seedのGPIOパターン、64バイトのデータ一致、BUSY中の保護、RX_ACK、エラー同時clear/set、模擬エンジンの完了通知です。

GDS評価結果は確定後に [GDS生成](gds-flow.md) へ記録します。
