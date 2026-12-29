# プロジェクト方針

## 目的と対象

- Tiny Tapeoutを使ったプロトコルエミュレータASICを開発する。
- 対象プロセスは **IHP CMOS5L (`ihp-sg13cmos5l`)**。公式テンプレートの `.github/workflows/gds.yaml` のPDK指定と整合させる。
- ベースは `https://github.com/TinyTapeout/ttihp-verilog-template` の `main`。公式リモート名は `upstream` とし、開発用の `origin` と混同しない。
- 初期環境準備と公式加算器サンプルのRTLsim・GDSフロー確認は完了。現在はホストI²C・GPIO・64バイトTX/RXを実装し、RTL検証とGDS評価を行う。
- 2026-12-29の追加依頼で、公式サンプルから60 MHzのホストI²C・GPIOレジスタへ移行する。CPU・プログラムメモリは未実装。TOPと直下のサブモジュールの2階層とする。
- RTLとHDLテストベンチは **SystemVerilog（`.sv`）** で記述し、ファイル名をモジュール名と一致させる。設計TOP名は **`tt_um_protocol_emulator`**。追加ラッパーは設けず2階層を維持する。
- 自分のGitHubリポジトリのリモート名は `origin`。公式の `upstream` は維持する。
- 文書・設定の保存だけのpushは必要に応じて `[skip ci]` を付ける。実行範囲を限定する場合は `workflow_dispatch` で必要なワークフローを明示して起動する。
- GitHub CLIでは操作先を自分のリポジトリに明示する。公式 `upstream` のワークフローを誤って対象にしない。
- 説明・作業記録は日本語で書く。既存ファイルとユーザーの変更を保護する。

## Gitブランチ運用

- 通常の開発・文書更新は **`dev`** ブランチで行う。機能ごとにブランチを分ける必要はない。
- `dev` へのcommit・pushも、実行前に変更内容と実行予定をユーザーへ伝える。事後報告だけで済ませない。
- **`main`** は確認済みの内容を置くブランチとする。Codexは `dev` で変更を準備し、`main` へのマージはユーザーが内容を確認したうえで自身で行う。
- 別の機能ブランチは、ユーザーから指定があった場合に作成する。
- 開発中のGitHub Actionsは対象リポジトリと `--ref dev` を明示して実行する。確定版の検証では対象コミット・ブランチを別途明示する。

## 文書の公開範囲（以後の作業にも適用）

- **`my_docs/` は個人用**。自分用メモ、対話の経緯、詳細な実行ログ、個人環境の設定、ローカルのバックアップはここに保存する。
- `my_docs/` は `.gitignore` でディレクトリ全体を除外する。`git add -f` 等で強制追加したり、GitHub・公開成果物に含めたりしない。
- **`docs/` は公開用**。回路の概要・仕様・使い方・再現可能な検証手順・公開可能な検証結果を記載する。初期状態のサンプルと将来実装する機能を区別する。
- `docs/` や他の追跡対象ファイルに、個人用の対話記録、実メールアドレス、OSユーザー名、ホスト名、接続先IP、個人環境の絶対パスを残さない。例はリポジトリ相対パスや一般的なプレースホルダーで記載する。
- 認証コード、トークン、秘密鍵、パスワードは、個人用メモにも保存しない。
- commit・push前には、追跡対象と差分だけでなく、author / committerのメールアドレスも確認する。このリポジトリの自分のコミットにはGitHubのnoreplyアドレスを使用する。
- `docs/` に残す検証結果は公開向けに要約し、詳細なコマンド出力やエラー対応の経緯は `my_docs/dev-log.md` に記録する。

## 開発環境

- Codex、Python 3、Git、GNU make、Icarus Verilog (`iverilog` / `vvp`)、GTKWaveを確認する。
- Python依存はプロジェクト直下の `.venv` に入れる。システムPythonへpipでインストールしない。
- 初期セットアップは `python3 -m venv .venv`、`source .venv/bin/activate`、`python -m pip install -r test/requirements.txt`。
- sudoのパスワードなどユーザー操作が必要な場合は実行コマンドを明記する。認証情報をログに保存しない。
- `.venv`、シミュレーション生成物、波形ファイルはGitの管理対象にしない。

## 現在のRTLと検証手順

- 初期の公式加算器はフロー確認済みの履歴として保持する。現在のRTLを加算器へ戻さない。Python依存と公式ワークフローは引き続き使用する。
- 現在のTOPは `tt_um_protocol_emulator`（`src/tt_um_protocol_emulator.sv`）、直下に `i2c_register_target`・`host_registers`・`host_mailbox` を配置する。仕様は `docs/host-interface.md`。
- TX/RX各64バイトのメールボックス、BUSY/DONE/ERROR、W1Cの原因別エラーを実装済み。診断LOOPBACKは内部コピーであり、CPUや外部プロトコル実行機能の代用とは扱わない。
- システムクロックは60 MHzを目標とする。`info.yaml` の `clock_hz` と `src/config.json` の `CLOCK_PERIOD`、テストベンチを整合させる。RTLsim合格を物理タイミング保証と扱わない。
- `ui[0]` をホストSCL（`host_i2c_scl`）、`uio[0]` をホストSDA（`host_i2c_sda`）に使用する。TOPの標準ポート名は維持し、内部信号とサブモジュールの端子名にはホストI²Cと分かる名前を使う。SDAのLow駆動要求は `host_i2c_sda_drive_low`。残りは入力7本・出力8本・双方向7本。
- 新規RTLファイルを追加・改名したら `info.yaml` の `source_files` と `test/Makefile` の `PROJECT_SOURCES`、TOPの参照を整合させる。
- ブロック構成や配線を変更したら、`docs/block-diagram.md` と編集元の `docs/diagrams/block-diagram.drawio`、閲覧用PNGも整合させる。
- プロジェクト直下から次を実行する。公式Makefileは `PWD` を参照するので、`make -C test` ではなく `cd test` を使う。

```bash
source .venv/bin/activate
cd test
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
make -B -f Makefile.mailbox SIM=icarus
python -m cocotb_tools.check_results mailbox-results.xml
```

- `make` の終了コードだけでは合格としない。`check_results` の終了コードとXMLのtests/failures/errorsを確認する。
- 結合テストの出力は `test/results.xml`・`test/tb.fst`・`test/sim_build/rtl/`、単体テストは `test/mailbox-results.xml`・`test/host_mailbox.fst`・`test/sim_build/mailbox/`。GUIが利用可能な端末では `gtkwave test/tb.fst test/tb.gtkw` で波形を確認できる。
- 実行コマンド、実測したツールバージョン、結果、エラーと対処、残作業を `my_docs/dev-log.md` に追記する。未実行の項目を成功と記録しない。

## ホストI²C初期実装の完了条件

1. devで既存の未コミット変更を保護し、TOP/サブモジュールの2階層を維持する。
2. 外部端子から100/400 kHzのI²C読書き、GPIO、リセットを検証する。内部レジスタの直接操作で通信検証を代用しない。
3. `make` と `check_results` が終了コード0で、XMLの失敗・エラーが0。非空のFSTも確認する。
4. GPIOによるSDAの上書きを防ぎ、未選択・リセット時は双方向端子を解放する。
5. `git diff --check` を行い、詳細結果は `my_docs/dev-log.md`、公開仕様と要約は `docs/` に記録する。
6. 旧加算器のGDS/precheck合格と現RTLの検証結果を区別する。commit・pushは事前にユーザーへ伝える。

## GDSフロー確認の手順と完了条件

- 公式加算器サンプルの1x1タイルでの物理フローは確認済み。現在の64バイトメールボックス構成は8x4でGDS評価を依頼済みだが、物理結果は未判定。対象コミットと実行結果を対応付け、確認前に面積やタイミングを合格と記載しない。
- 検証対象のRTL・テスト・コミットを明示し、`info.yaml` の公開用メタデータ・ピン説明を正しく設定する。
- 公式 `gds` ワークフローでGDS生成、precheck、ゲートsim、viewerを確認する。生成用PDK・ツールはGitHubのCI内で導入する。
- RTLの `test` と文書の `docs` ワークフローも確認する。
- 非空のGDSと関連成果物を取得し、使用PDK、生成対象コミット、precheck・ゲートsimの結果を確認する。
- 詳細ログとダウンロードした成果物は `my_docs/gds-bringup/` に保存し、公開可能な結果と再実行手順のみ `docs/` に記載する。
