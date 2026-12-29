# 公式サンプルのGDS生成

<!-- Modified 2026-12-29: distinguish the historical adder run from the host prototype. -->
この文書の実測結果は旧加算器サンプルのものです。現在のRTLは [ホストI²C初期実装](host-interface.md) に移行しており、そのGDS・タイミング検証はまだ行っていません。

## 確認対象

この工程では、公式テンプレートの8ビット加算器 `tt_um_example` を使い、IHP CMOS5L向けの物理設計フローを確認します。回路機能と公式テストは維持し、サンプル用に1x1タイルを使用します。プロトコルエミュレータ本体とコンペ用8x4タイルは今後の設計工程です。

- PDK: `ihp-sg13cmos5l`
- 公式アクション: `TinyTapeout/tt-gds-action@ttihp27a`
- 当時のRTL: `src/project.v`（下記の生成対象コミット時点。現在は `src/tt_um_protocol_emulator.sv` に移行）
- メタデータ: `info.yaml`
- フロー設定: `src/config.json`

## 実行前の準備

1. `info.yaml` のタイトル、公開用の作者名、回路説明、ピン説明を記入します。
2. [RTLシミュレーション](development.md)を通します。
3. GitHubリポジトリでActionsを有効にします。
4. GDSのviewerを使うため、Settings → Pages → SourceをGitHub Actionsに設定します。

## 実行方法

GitHubのActionsタブで `gds` を選び、`Run workflow` から対象ブランチを実行します。通常の開発には `dev` を使います。GitHub CLIでは次のように実行できます。`OWNER/REPOSITORY` は自分のリポジトリ名に置き換えます。

```bash
gh workflow run gds.yaml --repo OWNER/REPOSITORY --ref dev
gh workflow run test.yaml --repo OWNER/REPOSITORY --ref dev
gh workflow run docs.yaml --repo OWNER/REPOSITORY --ref dev
```

公式リモート `upstream` があるため、CLIでは `--repo` を明示して自分のリポジトリを対象にします。

確認済みの変更を `main` へ取り込むときはユーザーに確認し、確定版を検証する場合は `--ref main` を指定します。

## ジョブの役割

| ジョブ / ワークフロー | 確認する内容 |
| --- | --- |
| `gds` | 合成、配置配線、物理検証、GDSと提出用成果物の生成 |
| `precheck` | Tiny Tapeoutへの提出条件に沿った生成物のチェック |
| `gl_test` | 生成されたゲートネットリストとPDKの機能モデルを使う公式テスト |
| `viewer` | レイアウトの画像・3Dビュー用ファイルをGitHub Pagesへ配置 |
| `test` | 元のRTLを使う公式テスト |
| `docs` | メタデータ・説明文書のチェックとデータシート生成 |

## 成果物の取得

実行のArtifactsから必要なファイルを取得できます。

| Artifact | 内容 |
| --- | --- |
| `tt_submission` | GDS、OAS、LEF、ゲートネットリスト、PDK情報など |
| `precheck_reports` | precheckの結果 |
| `gatelevel_test_results` | ゲートsimの波形・テスト結果 |
| `gds_render` | レイアウト画像 |
| `GDS_logs` | 物理設計フローの詳細ログ・レポート |
| `PDF` | データシート（docsワークフロー） |

ローカルへ取得した成果物と詳細ログは、Git対象外の `my_docs/gds-bringup/` 以下に保存します。

## 合格の判断

- `gds` が成功し、非空のGDSが生成されていること。
- PDK情報が `ihp-sg13cmos5l` であること。
- `precheck` が成功していること。
- `gl_test` が成功し、XMLに失敗・エラーがないこと。
- RTLの `test` と文書の `docs` も成功していること。
- 生成対象のコミットIDと結果を対応付けること。

実行中のジョブを成功と扱わず、各ジョブと成果物を確認してから結果を記録します。このサンプルの合格は、今後作成するプロトコルエミュレータ本体の検証完了を示すものではありません。

## フロー確認結果（2026-12-29）

生成対象コミット: `96f155c082fffbc906f429a79c6e1fcc24ade8cf`。

| 確認項目 | 結果 |
| --- | --- |
| GDS生成 | PASS |
| precheck | PASS、10項目 / failures=0 / errors=0 / skipped=0 |
| 機能ゲートsim | PASS、tests=1 / failures=0 / errors=0 / skipped=0 |
| viewer | PASS |
| RTLsim | PASS、tests=1 / failures=0 / errors=0 / skipped=0 |
| 文書チェック・PDF生成 | PASS |

- 使用フロー: LibreLane 3.1.0。
- PDK: `ihp-sg13cmos5l`、バージョン `e73adb4045731ddec21634146d536380057f6a26`。
- GDS: `tt_um_example.gds`、305130 bytes。非空であり、GDSIIヘッダーを確認済み。
- 生成物の `commit_id.json` が生成対象コミットと一致。
- 最終メトリクス: routing DRC 0、Magic DRC 0、LVSエラー0。
- 標準セル数95（フィラーを除く）。ダイ面積31318.4 µm²。
- 機能ゲートsimの波形も生成済み。配置配線後のタイミング評価はフロー内のSTAで確認する。

公開結果:

- [GDS・precheck・ゲートsimの実行](https://github.com/KaiiTaso/protocol-emulator-asic/actions/runs/52495100346)
- [RTLテストの実行](https://github.com/KaiiTaso/protocol-emulator-asic/actions/runs/52495105201)
- [文書チェックの実行](https://github.com/KaiiTaso/protocol-emulator-asic/actions/runs/52495109715)
- [レイアウトviewer](https://kaiitaso.github.io/protocol-emulator-asic/)
