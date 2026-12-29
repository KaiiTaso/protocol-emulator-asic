# Sample testbench for a Tiny Tapeout project

<!-- Modified 2026-12-29: describe the 60 MHz host interface tests. -->
<!-- Modified 2026-12-29: use SystemVerilog and matching module/file names. -->

現在のDUTは `tt_um_protocol_emulator` です。SystemVerilogの `tb.sv` でオープンドレインSDAと外部GPIOの接続を模擬し、`test.py` でホストI²Cの読書き・GPIO・リセットをテストします。仕様と結果は [ホストインターフェース](../docs/host-interface.md) を参照してください。Python仮想環境を有効にし、`test/` に移動して実行します。

This is a sample testbench for a Tiny Tapeout project. It uses [cocotb](https://docs.cocotb.org/en/stable/) to drive the DUT and check the outputs.
See below to get started or for more information, check the [website](https://tinytapeout.com/hdl/testing/).

## Setting up

1. [Makefile](Makefile) の `PROJECT_SOURCES` と `info.yaml` の `source_files` をSystemVerilogのファイル一覧に揃えます。
2. [tb.sv](tb.sv) のDUT名と `info.yaml` の `top_module` を設計TOPに揃えます。

## How to run

To run the RTL simulation:

```sh
make -B
python -m cocotb_tools.check_results results.xml
```

ゲートsimには現在のRTLから生成したネットリストと対応するPDKが必要です。旧加算器のネットリストは使用できません。まず物理設計フローを実行して生成したネットリストを `gate_level_netlist.v` に用意します。

Then run:

```sh
make -B GATES=yes
```

If you wish to save the waveform in VCD format instead of FST format, edit tb.sv to use `$dumpfile("tb.vcd");` and then run:

```sh
make -B FST=
```

This will generate `tb.vcd` instead of `tb.fst`.

## How to view the waveform file

Using GTKWave

```sh
gtkwave tb.fst tb.gtkw
```

Using Surfer

```sh
surfer tb.fst
```
