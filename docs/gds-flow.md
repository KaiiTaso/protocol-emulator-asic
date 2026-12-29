<!-- Modified 2026-12-30: document current GDS evaluation separately from the verified historical sample. -->
# GDS生成と検証結果

## 現在の評価対象

ホストI²C・GPIO・TX/RX各64バイトのメールボックスを含むコミット `90f6c66cfb6bf2bb0d775ef858ad67062a0aaf76` を評価対象にしています。CPU・命令メモリ・外部プロトコル実行機能は未実装です。

- TOP: `tt_um_protocol_emulator`
- 対象: IHP CMOS5L、PDK指定 `ihp-sg13cmos5l`
- 面積設定: `info.yaml` の `tiles: "8x4"`
- クロック目標: 60 MHz、`CLOCK_PERIOD: 16.666666` ns
- 公式アクション: `TinyTapeout/tt-gds-action@ttihp27a`
- RTL: `src/tt_um_protocol_emulator.sv` と直下の3サブモジュール

**この文書では、現在のGDS・面積・タイミング等をまだ合格と判定していません。** 結果を取得し、生成対象コミットと対応付けてから更新します。

| 確認項目 | この文書で確認済みの状態 |
| --- | --- |
| ローカルRTLsim | 結合6件・単体4件、合計10件PASS、失敗・エラー0 |
| GitHub RTLテスト | 同じ10件PASS |
| GDS生成 | 実行を依頼済み、結果確認待ち |
| precheck | 結果確認待ち |
| 機能ゲートsim | 結果確認待ち |
| 面積・使用セル数 | 実測値の確認待ち |
| 60 MHzでのSTA | 結果確認待ち |

- [現在のGDS・precheck・ゲートsim実行](https://github.com/KaiiTaso/protocol-emulator-asic/actions/runs/52541197949)
- [現在のRTLテスト実行](https://github.com/KaiiTaso/protocol-emulator-asic/actions/runs/52541202503)

診断LOOPBACKは両バッファを動作確認し、面積評価対象に含めるための内部コピーです。CPUを実装したことや、将来のCPU・命令メモリまで8x4に収まることを示すものではありません。

## 実行方法

先に [RTLsim](development.md) を通し、対象ブランチ・コミット・`info.yaml`・`src/config.json` を確認します。viewerを使う場合はGitHub PagesのSourceをGitHub Actionsに設定します。

GitHubのActionsタブで `gds` → `Run workflow` を選ぶか、CLIで次を実行します。`OWNER/REPOSITORY` は自分のリポジトリ名へ置き換えます。

```bash
gh workflow run gds.yaml --repo OWNER/REPOSITORY --ref dev
gh workflow run test.yaml --repo OWNER/REPOSITORY --ref dev
gh workflow run docs.yaml --repo OWNER/REPOSITORY --ref dev
```

公式リモート `upstream` があるため、`--repo` を明示します。各実行の対象SHAを確認し、違うコミットの結果を混在させないでください。`main` への取り込みはリポジトリ所有者がレビュー後に行い、確定版の検証では対象ブランチを別途指定します。

## ジョブと成果物

| ジョブ | 内容 |
| --- | --- |
| `gds` | 論理合成・配置配線・物理検証・提出用GDS生成 |
| `precheck` | Tiny Tapeout提出条件のチェック |
| `gl_test` | 生成したゲートネットリストで結合テストを実行 |
| `viewer` | レイアウト表示用のファイルをGitHub Pagesへ配置 |
| `test` | RTL結合テストとメールボックス単体テスト |
| `docs` | メタデータ・説明文書のチェックとPDF生成 |

| Artifact | 内容 |
| --- | --- |
| `tt_submission` | GDS・OAS・LEF・ネットリスト・PDK情報など |
| `GDS_logs` | 各工程のログ、最終メトリクス、面積・タイミング等のレポート |
| `precheck_reports` | precheckの結果 |
| `gatelevel_test_results` | ゲートsimのXMLと波形 |
| `gds_render` | レイアウト画像 |
| `test-results` | RTLテストのXMLと波形 |
| `PDF` | データシート（docsワークフロー） |

詳細ログや取得した成果物はGit対象外の `my_docs/` 以下に保存し、公開向けの要約だけをこの文書へ反映します。

## 面積・検証の判定

- 非空のGDSとPDK情報、`commit_id.json` の生成対象SHAを確認する。
- フィラーを除く標準セル面積をコア面積と比較し、使用率とセル数を記録する。フィラーを含む総インスタンス面積を論理回路の使用率と取り違えない。
- TX/RX両メモリが最適化で消えていないか、合成結果とネットリストも確認する。
- 配置配線の成功だけでなく、DRC/LVS、precheck、STA、ゲートsimの結果を確認する。
- XMLの失敗・エラー・スキップも確認し、実行中や未取得の結果をPASSと記載しない。

ゲートsimは機能モデルを使うもので、SDF遅延シミュレーションとは区別します。タイミングはSTA結果で確認します。

## 旧加算器サンプルの結果（履歴）

2026-12-29、公式8ビット加算器 `tt_um_example` を **1x1** タイルで確認しました。対象コミットは `96f155c082fffbc906f429a79c6e1fcc24ade8cf`。この結果を現在のメールボックス構成へ流用しません。

| 項目 | 旧サンプルの結果 |
| --- | --- |
| GDS生成・viewer | PASS |
| precheck | 10項目、失敗・エラー0 |
| RTLsim・機能ゲートsim | それぞれ1件PASS |
| 文書チェック・PDF生成 | PASS |
| GDSファイル | `tt_um_example.gds`、305130 bytes |
| 標準セル数（フィラーを除く） | 95 |
| 標準セル面積 | 874.541 µm² |
| ダイ面積 | 31318.4 µm² |
| routing / Magic DRC、LVSエラー | いずれも0 |

使用フローはLibreLane 3.1.0、PDKは `ihp-sg13cmos5l`、バージョン `e73adb4045731ddec21634146d536380057f6a26` でした。

- [旧GDS・precheck・ゲートsim](https://github.com/KaiiTaso/protocol-emulator-asic/actions/runs/52495100346)
- [旧RTLsim](https://github.com/KaiiTaso/protocol-emulator-asic/actions/runs/52495105201)
- [旧文書チェック](https://github.com/KaiiTaso/protocol-emulator-asic/actions/runs/52495109715)
