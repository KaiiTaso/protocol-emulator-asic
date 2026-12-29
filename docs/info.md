<!-- Modified 2026-12-30: describe the 60 MHz I2C host and 64-byte mailboxes. -->
<!---
This file provides the project datasheet body. Pin assignments are defined in info.yaml.
-->

## How it works

IHP CMOS5L向けのプロトコルエミュレータASICを開発しています。現在は60 MHzを目標とするホストI²C、GPIO、送受信各64バイトのメールボックスを実装しています。CPU・命令メモリ・外部プロトコル実行機能は未実装です。

SystemVerilogのTOPは `tt_um_protocol_emulator`、その直下に `i2c_register_target`・`host_registers`・`host_mailbox` を置く2階層です。

![現在のブロック接続](diagrams/block-diagram-overview.png)

- ホストSCLは `ui[0]`（`host_i2c_scl`）、SDAは `uio[0]`（`host_i2c_sda`）。7ビットI²Cアドレスは `0x42` です。
- 残りの端子は入力7本・出力8本・双方向7本で、GPIOとして設定・読出しできます。
- メールボックスはTX/RX各64バイト、状態はBUSY・DONE・ERROR・TX_READY・RX_VALIDで管理します。
- リセット中・非選択時は `uo_out=0`、双方向端子は解放します。
- 診断用LOOPBACKはTX→RXの内部コピーです。外部通信を行うCPUの代用ではありません。

主要なホストレジスタは次のとおりです。

| Address | 名前 | 内容 |
| --- | --- | --- |
| `0x02` | CONTROL | bit 0でGPIO出力を許可 |
| `0x03` | STATUS | bit 2 BUSY、3 DONE、4 ERROR、5 TX_READY、6 RX_VALID、7 LOOPBACK_ACTIVE |
| `0x0A` / `0x0B` | TX_LEN / RX_LEN | 送信長・受信長、各0〜64バイト |
| `0x0C` | COMMAND | `01` TX_COMMIT、`02` RX_ACK、`04` ABORT、`08` CLEAR_DONE、`10` LOOPBACK（16進） |
| `0x0D` | ERROR_FLAGS | 原因別エラー。1を書いたビットだけ解除 |
| `0x40`〜`0x7F` | TX_DATA | ホストが送信データを書き込む64バイト |
| `0x80`〜`0xBF` | RX_DATA | 結果を読み出す64バイト。RX_ACKまで保持 |

8ビットのレジスタアドレスに続いてデータを転送し、連続アクセスでアドレスが加算されます。読出しはアドレス設定後のrepeated STARTに対応します。SDAはLow駆動と解放のみで、SCLのclock stretchingは行いません。

詳細は [ホストインターフェース仕様](host-interface.md) と [編集可能なブロック図](block-diagram.md) を参照してください。

## How to test

仮想環境を有効にして `test/` で実行します。

```bash
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
make -B -f Makefile.mailbox SIM=icarus
python -m cocotb_tools.check_results mailbox-results.xml
```

RTLsimは結合6件・単体4件、合計10件の合格を確認しています。100/400 kHzのI²C、GPIO、64バイトのデータ一致、状態・エラー・リセットを検証します。セットアップは [開発手順](development.md) を参照してください。

実機での診断は、TX_DATAとTX_LENを設定し、COMMANDに`0x10`を書き、DONEとRX_VALIDを確認してRXを読み出します。読出し後はCOMMAND=`0x02`でRXを解放します。エラーがあればERROR_FLAGSで原因を確認し、1を書いて解除します。

通常のTX_COMMITは将来の実行エンジンへの要求です。現TOPではそのエンジンが未接続のためBUSYのまま待ち、ABORTまたはresetで終了します。

## External hardware

RTLシミュレーションに外部ハードウェアは不要です。実機では60 MHzのクロック、I²Cコントローラ、SCL/SDAのプルアップを用意します。GPIO出力を有効にする前に、接続先との出力競合がないことを確認してください。
