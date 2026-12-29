# 現在のブロック図・配線

<!-- Modified 2026-12-30: add the mailbox, register read mux, and third diagram page. -->
60 MHzを目標とするホストI²C・GPIO・64バイトTX/RXの接続図です。CPU・プログラムメモリ・プロトコル実行エンジンは未実装です。

編集用ファイル: **[block-diagram.drawio](diagrams/block-diagram.drawio)**

draw.io / diagrams.netで開くと、次の3ページを編集できます。灰色の箱はTOPまたはメールボックス内の配線・論理を説明するもので、追加のRTLモジュールではありません。モジュール階層はTOPと直下の3サブモジュールの2階層です。

## 1. 全体ブロック接続

![現在のTOP、I²C、レジスタ、GPIO、共通制御の接続](diagrams/block-diagram-overview.png)

| ブロック | ソース | 役割 |
| --- | --- | --- |
| `tt_um_protocol_emulator` | [tt_um_protocol_emulator.sv](../src/tt_um_protocol_emulator.sv) | TOP、端子割当て、リセット、出力ガード |
| `u_host: i2c_register_target` | [i2c_register_target.sv](../src/i2c_register_target.sv) | ホストI²Cの入力同期・状態機械・レジスタアクセス |
| `u_registers: host_registers` | [host_registers.sv](../src/host_registers.sv) | レジスタ、GPIO入力同期、GPIO出力設定 |
| `u_mailbox: host_mailbox` | [host_mailbox.sv](../src/host_mailbox.sv) | 64バイトTX/RX、有効マスク、転送状態、エラー、診断コピー |

共有レジスタバスは次の4信号です。専用のバスクロックはなく、すべて共通の `clk` で動作します。書込み信号はGPIOとメールボックスへ分配し、各回路がアドレスをデコードします。読出し値はTOPのMUXで選択します。

| 信号 | 幅 | 向き |
| --- | --- | --- |
| `reg_addr[7:0]` | 8 bit | I²C → GPIO・メールボックス |
| `reg_wdata[7:0]` | 8 bit | I²C → GPIO・メールボックス |
| `reg_write` | 1 bit | I²C → GPIO・メールボックス |
| `reg_rdata[7:0]` | 8 bit | GPIOまたはメールボックス → TOPのMUX → I²C |

加えて `mailbox_status[5:0]` をメールボックスからGPIOレジスタへ接続し、共通STATUSのbit 7:2に反映します。TOPの `mailbox_select` は `0x0A`〜`0x0F`・`0x40`〜`0xBF` でメールボックスを選びます。

ホストSCLは `ui_in[0]`、ホストSDAは `uio[0]` を使用します。残りは入力7本・出力8本・双方向7本です。各レジスタの詳細は [ホストインターフェース仕様](host-interface.md) を参照してください。

## 2. I/O・リセット詳細

![SDAの入力とLow駆動、GPIOの出力接続、リセットの詳細](diagrams/block-diagram-io-detail.png)

- SDA入力は `uio_in[0] → host_i2c_sda`。出力値は常に `uio_out[0]=0` とし、`host_i2c_sda_drive_low` と `outputs_enabled` で出力許可を決めます。Highは外付けプルアップによります。
- SCLは `ui_in[0] → host_i2c_scl` の入力だけです。このホストI²Cターゲットはclock stretchingを行いません。
- `GPIO_ENABLE=0` ではレジスタ側で `gpio_out=0`、`bidir_oe=0` にします。設定値自体は保持します。
- TOPは `outputs_enabled` により `uo_out` と `uio_oe` をさらに保護します。`uio_out` は `{bidir_out, 1'b0}` です。GPIOレジスタからSDAの出力許可を変更できません。
- `rst_n & ena` を `reset_request_n` とし、非同期にリセットをかけます。解除は `reset_sync` の2段FFを経由し、その2段目を全サブモジュールの `rst_n` に接続します。
- `outputs_enabled = reset_request_n & core_rst_n`。リセット中・非選択時は `uo_out=0`、すべての双方向端子は解放します。

## 3. ホストメールボックス

![64バイトのTXとRX、制御、将来エンジンとの接続](diagrams/block-diagram-mailbox.png)

TXは `0x40`〜`0x7F`、RXは `0x80`〜`0xBF` に対応します。指定長のTXデータが揃った後に開始し、受信結果はRX_VALID後にまとめて公開します。通常のTX_COMMITは将来のエンジン待ち、診断LOOPBACKは内部コピーです。エンジン入力は現TOPでは非アクティブに固定し、単体テストだけで模擬エンジンを接続します。

## 編集方法

1. `diagrams/block-diagram.drawio` をdraw.ioで開きます。VS Codeで対応エディタを利用する場合も、同じファイルを開けます。
2. ページを選び、ブロック・配線・ラベルを編集します。
3. Markdown閲覧用のPNGも同じページ内容で書き出し、図とRTLの接続を揃えます。

PNGは閲覧用プレビューです。編集元は `.drawio` ファイルです。この図は機能と配線を説明するものであり、物理配置やタイミング保証を示すものではありません。
