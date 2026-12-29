# プロジェクト方針

## 目的と対象

- Tiny Tapeoutを使ったプロトコルエミュレータASICを開発する。
- 対象プロセスは **IHP CMOS5L (`ihp-sg13cmos5l`)**。公式テンプレートの `.github/workflows/gds.yaml` のPDK指定と整合させる。
- ベースは `https://github.com/TinyTapeout/ttihp-verilog-template` の `main`。公式リモート名は `upstream` とし、開発用の `origin` と混同しない。
- 初期作業はローカル環境準備と公式サンプルのRTLシミュレーションまで。追加依頼によりGitへの記録・GitHubへの公開を行い、現在は公式サンプルのGDS生成、precheck、ゲートレベルシミュレーションまで確認する。
- 自分のGitHubリポジトリのリモート名は `origin`。公式の `upstream` は維持する。
- 文書・設定の保存だけのpushは必要に応じて `[skip ci]` を付ける。実行範囲を限定する場合は `workflow_dispatch` で必要なワークフローを明示して起動する。
- GitHub CLIでは操作先を自分のリポジトリに明示する。公式 `upstream` のワークフローを誤って対象にしない。
- 説明・作業記録は日本語で書く。既存ファイルとユーザーの変更を保護する。

## Gitブランチ運用

- 通常の開発・文書更新は **`dev`** ブランチで行う。機能ごとにブランチを分ける必要はない。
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

## サンプルと検証手順

- 初期検証では `src/project.v`、`test/test.py`、`test/tb.v`、`test/Makefile` と公式の依存指定を維持する。
- サンプルの `tt_um_example` は8ビット加算器。`uo_out = (ui_in + uio_in) mod 256`、`uio_out = 0`、`uio_oe = 0`。
- 公式テストは入力20と30に対して出力50を確認する。サンプル合格をプロトコルエミュレータの機能検証完了とは扱わない。
- プロジェクト直下から次を実行する。公式Makefileは `PWD` を参照するので、`make -C test` ではなく `cd test` を使う。

```bash
source .venv/bin/activate
cd test
make -B SIM=icarus
python -m cocotb_tools.check_results results.xml
```

- `make` の終了コードだけでは合格としない。`check_results` の終了コードとXMLのtests/failures/errorsを確認する。
- 出力は `test/results.xml`、`test/tb.fst`、`test/sim_build/rtl/`。GUIが利用可能な端末では `gtkwave test/tb.fst test/tb.gtkw` で波形を確認できる。
- 実行コマンド、実測したツールバージョン、結果、エラーと対処、残作業を `my_docs/dev-log.md` に追記する。未実行の項目を成功と記録しない。

## 今回の完了条件

1. 対象ディレクトリと適用されるAGENTS.mdを確認し、既存ファイルを破壊せずに独立した開発用Gitリポジトリを用意する。
2. ベースとした公式 `upstream/main` のコミットID、リモート、開発ブランチを記録する。
3. 必須ツールを確認し、公式Python依存を `.venv` に導入する。
4. 公式サンプルRTLとテストを維持したままRTLsimがPASSし、`check_results` が終了コード0、XMLの失敗・エラーが0となる。
5. 非空の波形ファイルを生成し、GUIの表示確認を行ったかどうかを明記する。
6. `git diff --check` と公式ベースとのRTL・テスト差分確認を行い、`my_docs/dev-log.md` に結果と次の作業を記録する。公開可能な概要のみを `docs/` に反映する。

## GDSフロー確認の手順と完了条件

- 現段階は公式加算器サンプルを1x1タイルで使い、IHP CMOS5L向けの物理設計フローを確認する。エミュレータ本体とコンペ用8x4タイルは今後の設計工程。
- RTL機能と公式テストを維持し、`info.yaml` の公開用メタデータ・ピン説明を正しく設定する。
- 公式 `gds` ワークフローでGDS生成、precheck、ゲートsim、viewerを確認する。生成用PDK・ツールはGitHubのCI内で導入する。
- RTLの `test` と文書の `docs` ワークフローも確認する。
- 非空のGDSと関連成果物を取得し、使用PDK、生成対象コミット、precheck・ゲートsimの結果を確認する。
- 詳細ログとダウンロードした成果物は `my_docs/gds-bringup/` に保存し、公開可能な結果と再実行手順のみ `docs/` に記載する。
