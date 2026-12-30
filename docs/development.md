# 開発者向けの手引き

Rolust の開発に加わる人向けです。使う人向けの手順書は [docs/guide/](guide/README.md) にあります。貢献の流れは [CONTRIBUTING.ja.md](../CONTRIBUTING.ja.md)（英語版は `CONTRIBUTING.md`）にあります。

## ディレクトリ構成

| ディレクトリ | 内容 |
|---|---|
| `packages/core` | ドメインモデルと純粋なビジネスロジック（差分算出・保全方式マージ）。AWS SDK に依存しない |
| `packages/api` | Lambda ハンドラ・DynamoDB リポジトリ・IAM クライアント |
| `packages/web` | 管理画面（React + AWS Cloudscape Design System / SPA） |
| `packages/edge-auth` | CloudFront viewer-request の認証（Lambda@Edge。Basic 認証または Cognito の OIDC。`auth_mode` で選ぶ） |
| `infra` | Terraform 一式 |
| `cloudformation` | ターゲットアカウントに Reader・Manager のロールを作る CloudFormation テンプレートと、その権限の不変条件のテスト |
| `docs/guide` | 利用者向けの手順書。Release の tarball に同梱される |
| `docs/tarball-agent-instructions.md` | 利用者の AI コーディングエージェント向けの指示書の正本。`build-release.sh` が tarball の直下に `AGENTS.md`（複写）と `CLAUDE.md`（`@AGENTS.md` の 1 行）として入れる。リポジトリ直下の `CLAUDE.md` は開発者向けで、tarball に入らない |
| `docs/design` | 要件・画面設計・IAM ポリシー設計・CI/CD の設計の正本 |
| `docs/superpowers` | 2026-09-23 以降の設計書（`specs/`）と実装計画（`plans/`） |
| `docs/runbooks` | 実 AWS を要する実測（モックでは確かめられない層）の手順書 |

2026-09-23 より前の AI-DLC 時代の経緯（`aidlc/`）と、旧リポジトリの履歴・Issue・PR は、この木には持ち越していません。旧リポジトリ（`rolust-legacy`、非公開）に残っています（Issue #182 により 2026-11-04 追記）。

## コマンド

```bash
npm run lint        # ESLint（flat config）
npm run typecheck   # tsc --noEmit（4 パッケージすべて）
npm run test        # Vitest（ユニットテストのみ）
npm run test:coverage   # カバレッジの計測（合否ゲートではない）
npm exec -- e2e-web install chromium --with-deps # Linux / CI の E2E 用 Chromium（初回・環境構築時）
npm exec -- e2e-web install chromium             # Windows の Git Bash 用 Chromium（初回・環境構築時）
npm run test:e2e    # e2e.com の E2E スモークテスト（AWS 接続なし）
node --test scripts/run-e2e.test.mjs   # E2E の起動スクリプトの回帰テスト（Issue #309）
npm run build       # Lambda バンドル + SPA ビルド

npm run dev --workspace @rolust/web    # SPA の開発サーバ
```

E2E は Chromium 上で実際の SPA とルーティングを通します。API はテスト専用の固定応答サーバを使い、AWS リソースの読み書き、認証情報、AI モデル/API キーを必要としません。テストランナーが SPA と API を起動・終了します。実行スクリプトは匿名の利用統計を無効にします。Linux と CI では初回に `e2e-web install chromium --with-deps` を実行してください。Windows の Git Bash では `--with-deps` を付けず、`e2e-web install chromium` を実行してください（`--with-deps` は Linux のシステムパッケージ用です）。ブラウザE2Eは Node.js 24.8 以上が必要です（CI は Node 24）。Windows の Git Bash からも WSL なしで `npm run test:e2e` を実行できます。

ローカルの SPA から別オリジンの API を叩く場合は `.env.example` をコピーして `.env` を作り、`VITE_ROLUST_API_BASE_URL` を設定してください。**`.env` に AWS の認証情報を書かないでください。** 認証情報は実行ロールまたはローカルの AWS 認証情報チェーンから取得されます。

CI（`.github/workflows/ci.yml`）と同じ検査は、**まとめて手元で走らせられます**（Issue #199）。この CI は全ジョブが AWS の資格情報を持たないため、原理的に全部ローカルで再現できます。

```bash
./.github/scripts/ci-local.sh                    # ci.yml の 7 ジョブすべて
./.github/scripts/ci-local.sh secrets iac-scan   # 指定したジョブだけ
./.github/scripts/ci-local.sh --list             # ジョブの一覧
```

固定版（Terraform・cfn-lint・trivy・gitleaks）は `ci.yml` から読み、手元の版が違えばその場で失敗します（黙って別の版で走らせません）。`trivy` は `.ci-local/bin` へ自動取得し、SHA-256 を照合します。手元の Node と一致しない版（CI の matrix の版が手元と違うときのその版）は `SKIP` として要約に出ます — **`SKIP` がある実行は CI の全ジョブを覆っていません**。

`ci-local.sh node` は Chromium を用意して E2E スモークテストも実行します。ブラウザが使えるローカル環境で実行してください。

個別の検査は次のとおりです。変更に関係するものを、push の前に CI と同じ版・同じ引数で走らせてください。

```bash
./.github/scripts/plan-guard.test.sh                 # plan-guard の回帰テスト（jq が必要）
./.github/scripts/release.test.sh                    # Release の tarball を作る・検査するスクリプトの回帰テスト
./.github/scripts/guide-parity.sh                    # 英語版と日本語版の見出しの階層の列の一致（docs/guide/en/ と、ルートの *.ja.md。Issue #283）
./.github/scripts/guide-parity.test.sh               # その検査の回帰テスト
./.github/scripts/agent-rules-parity.sh              # 規則ファイル（.claude/rules/）と Copilot CLI の入口の対応（Issue #276）
./.github/scripts/agent-rules-parity.test.sh         # その検査の回帰テスト
./scripts/trial-site/test.sh                        # 試用サイトの運用スクリプトの回帰テスト（AWS 接続なし。Issue #307）
./scripts/deploy/test.sh                            # 環境を名指しする反映スクリプトの回帰テスト（AWS 接続なし。Issue #313）
./cloudformation/target-roles.test.sh                # ターゲット側ロールのテンプレートの不変条件
./.github/scripts/protected-values-guard.sh          # 保護値の検査（gitleaks 8.30.1 が必要）
(cd infra && terraform fmt -check -recursive && terraform init -backend=false && terraform validate)
```

### CI が走る時と、Release の前

CI は、`main` 向けの PR の作成・追加 push、`main` への push（merge）、手動実行で走ります（Issue #252 により 2026-11-04 訂正。訂正前は、`main` への push では走りませんでした。非公開の間の GitHub Actions の利用上限のためで、旧 #213 の決定です）。merge の結果の検査は、`main` への push の CI が受け持ちます。

**Release のタグを打つ前に**、`main` の最新の CI が緑であることを確かめ、手元でも検査を走らせてください。手元と GitHub 上のどちらでも構いません。

```bash
git switch main && git pull --ff-only
./.github/scripts/ci-local.sh                 # 手元で（版が合わない SKIP は、その理由を読む）
gh workflow run ci.yml --ref main             # または GitHub 上で。結果は gh run list --workflow ci.yml
```

Release の流れ（`CHANGELOG.md` の見出しを版に改める PR → 検査 → タグ）は [CONTRIBUTING.ja.md](../CONTRIBUTING.ja.md) の「Release を出す（メンテナー）」にあります。タグを打つ前に、`CHANGELOG.md` にその版の節があることを確かめてください（無ければ `release.yml` の検査が落ちます）。手元では `./.github/scripts/changelog-section.sh vX.Y.Z` で取り出せます。

公開したリポジトリは Actions に利用上限が無いので、`push` のトリガを戻しました（Issue #252。`docs/design/ci-config.md` D-1）。

## テストの方針

アプリケーションコード（`packages/`）は **TDD** で書きます。失敗するテストを先に書き、失敗を確かめてから実装します。5 画面すべてに画面単位のテストがあります。Terraform・CI 設定・文書は、`terraform validate`・plan-guard・grep などの機械的な判定で検証します。

`npm run test` は AWS SDK を `aws-sdk-client-mock` でスタブしており、**実行で実 AWS を呼ぶことはありません**。カバレッジ（`npm run test:coverage`）は**計測して記録するだけで合否ゲートではありません**。

### 統合テスト

実 AWS に対する統合テストは別扱いです。

```bash
source .local/rolust.env && ROLUST_INTEGRATION=1 npm run test:integration
```

信頼ポリシーの反映は、実 IAM API の呼び出しそのものが要件であり、モックでは検証できません。このテストは**対象ロールの信頼ポリシーを実際に書き換え、終了時に実行前の状態へ復元します**。誤って実行しないよう二重に止めてあります。

1. `vitest.config.ts` が `*.integration.test.ts` を除外しているので `npm run test` からは走らない
2. `ROLUST_INTEGRATION=1` が無ければ全件スキップされる

**誰が走らせるか**: PR の貢献者は走らせなくてかまいません。CI でも走りません。実 AWS に触れる変更（信頼ポリシーの反映、権限の昇格にかかわる面）は、メンテナーが実測します。

**走らせるときの前提**（実行する人が事前に用意します。テストは作成も削除もしません）:

- 2 つの AWS アカウント（DEPLOY: Rolust のデプロイ先、TARGET1: クロスアカウントの確認用）のプロファイルがあり、それぞれ対象ロールの信頼ポリシーを読み書きできること（`iam:GetRole`・`iam:UpdateAssumeRolePolicy`）。
- 固定名のロール 3 本が実在すること。名前と役割は `packages/api/src/integration/real-iam.integration.test.ts` の冒頭の表にあります。
- DEPLOY に IAM ユーザ `test1@example.com`〜`test3@example.com` が実在すること（IAM は実在しないプリンシパルを拒否します）。
- 環境変数 `ROLUST_INTEGRATION_{DEPLOY,TARGET1}_{PROFILE,ACCOUNT}` を設定すること。**既定値はありません。** 書き込みの前に、プロファイルのアカウントが期待と一致するかを STS で照合し、違えば書き込まずに失敗します（誤ったアカウントの同名ロールを書き換えないため）。
- 個人の値は、gitignore した `.local/` に置きます。雛形は `.local/rolust.env.example` で、`.local/rolust.env` に写して値を入れ、`source` で読み込みます。プロファイル名はリポジトリで強制しません。標準の `AWS_PROFILE` と、この個人設定を使います。

## 反映（メンテナー）

反映先が複数あるときは、環境名を必ず指定する `scripts/deploy/rolust-env.sh` を使います（Issue #313）。`infra/` で `terraform plan`・`apply` を直接実行しないでください。

```bash
./scripts/deploy/rolust-env.sh jump plan     # ビルド → 照合 → plan → plan-guard → 変更点の一覧
./scripts/deploy/rolust-env.sh jump apply    # 直前の plan だけを反映 → キャッシュ無効化 → 動作確認
./scripts/deploy/rolust-env.sh jump verify   # 動作だけを確かめる
```

環境ごとの設定は `.local/env/<環境名>/`（gitignore 済み）に置きます。

| ファイル | 内容 | 雛形 |
|---|---|---|
| `env` | プロファイル・リージョンと、照合する期待値 | `scripts/deploy/env.example` |
| `backend.hcl` | state の場所 | `infra/backend.hcl.example` |
| `terraform.tfvars` | Terraform の変数 | `infra/terraform.tfvars.example` |

- `infra/terraform.tfvars` は置きません。どの環境の plan でも自動で読み込まれ、別の環境の値が混ざるためです。あればスクリプトが止まります。
- アカウント・state の場所・`project_name`・`trial_enabled` が期待値と違うとき、plan の後にコード・成果物・設定が変わったときは、反映の前に止まります。
- 試用中の利用者がいるときも止まります。開いたままの画面が動かなくなりうることを了承して進めるなら、`apply --allow-active-trial` を使います。
- plan ファイルには API キーの値が入るので、反映の後に自動で消します。反映しないことにした plan は `.local/env/<環境名>/plan/` を消してください。

## 改行コード

改行コードは LF に固定しています（`.gitattributes` の `* text=auto eol=lf`。Issue #235 により 2026-11-03 追記）。Windows で CRLF のファイルを編集しても、`git add` の時点で LF にそろうので、改行だけの差分は出ません。`git config core.autocrlf` の設定は要りません。

- 改行だけを変えたコミットは `.git-blame-ignore-revs` に登録します。GitHub の画面では自動で効きます。手元で `git blame` に効かせるには、`git config blame.ignoreRevsFile .git-blame-ignore-revs` を一度実行します。今は登録するコミットがありません（旧リポジトリで登録していた 1 件は、履歴を持ち越していないので外しました。Issue #182 により 2026-11-04 訂正。訂正前は `aidlc/` を `-text` にする記述もあったが、`aidlc/` がこの木に無いので削除した）。

## 英語表記の用語対応

画面と API のメッセージの英語表記は、次の表に従います（旧 Issue #94 で定めた用語。`packages/core/src/messages/en.ts` が参照します）。

| 日本語 | English |
|---|---|
| ユーザプール | user pool |
| IAMユーザ（画面 1） | IAM users |
| IAMロール管理（画面 2） | IAM roles |
| IAMロール割り当て（画面 3） | Role assignments |
| 差分確認・反映（画面 4） | Review and apply |
| 申請履歴（画面 5） | Request history |
| 申請（ChangeRequest） | request |
| 下書き / 反映済み / 失敗 / 破棄 | Draft / Applied / Failed / Discarded |
| 反映（する） | apply |
| 信頼ポリシー | trust policy |
| 管理対象タグ | managed tag |
| ロールロック | role lock |
| プリンシパル | principal |
| 割り当て | assignment |
| 凍結入力 | frozen input |
| 属性列 | attribute column |
| 保全方式 | preservation merge |

## エージェントの設定（Claude Code・Copilot CLI）

開発では Claude Code と GitHub Copilot CLI のどちらも使えます（Issue #275）。規約の本文は 1 か所に保ち、エージェントごとに複写しません。

| ファイル | 役割 |
|---|---|
| `CLAUDE.md` | 規約の本文の正本。Claude Code も Copilot CLI も読む |
| `.claude/rules/*.md` | 領域別の規則の正本。Claude Code は `paths` に合うファイルを読んだときに読み込む。Copilot CLI は自動では読まない |
| `.github/copilot-instructions.md` | Copilot CLI の入口。常に要る規則（`shell-and-aws-cli.md`）を `@` で取り込み、Copilot CLI だけに要る補足を書く |
| `.github/instructions/*.instructions.md` | Copilot CLI のパス別の入口。`applyTo` に合うファイルを扱うとき、対応する `.claude/rules/*.md` を先に読ませる 1 行だけを書く |

`.claude/rules/` に規則ファイルを足す、または `paths` を変えるときは、対応する `.instructions.md` の `applyTo` も同じ PR で直します。`./.github/scripts/agent-rules-parity.sh` が、`paths` と `applyTo` の集合の一致、入口の本文が規則ファイルを指すこと、`paths` を持たない規則（常時の規則）を `copilot-instructions.md` が `@../.claude/rules/<名前>.md` の行で取り込んでいることを検査します。CI の `release-artifacts` ジョブと `ci-local.sh` で走り、読めない形（`paths` のインライン配列など）は通さずに落とします（Issue #276）。`AGENTS.md` は置きません。Copilot CLI は `CLAUDE.md` と `AGENTS.md` を両方読むので、本文が二重に載るためです。Codex など別のエージェントを足すときに、`AGENTS.md` へ本文を移す案を検討します。`.claude/settings.json` の権限は各エージェントの個人設定で、共有しません。

### Copilot CLI の実測（1.0.118・Windows、2026-12-02）

- ルートの `CLAUDE.md` は読まれます。
- `@` は、ファイルからの相対（`.github/copilot-instructions.md` の `@../.claude/rules/x.md`）もルートからの相対も展開されます。ファイルからの相対で書きます。
- `.claude/rules/` は自動では読まれず、`paths` も効きません。`applyTo` に合うファイルを読むと `*.instructions.md` が読まれ、その「規則ファイルを読め」の 1 行に従って `.claude/rules/*.md` まで読みます。カンマ区切りの `applyTo`（`"infra/**,.github/**"`）は、2 つ目以降の glob も効きます。
- 既定のシェルは PowerShell です。`CLAUDE.md` と規則のコマンドは Bash 構文なので、`*.sh` は `bash ./x.sh` で呼びます。実測（2026-12-03）では、Copilot CLI 経由の `bash ./t.sh` は Git Bash（`MINGW64`、bash 4.4）で動き、`./t.sh` は出力なしで実行されませんでした。PowerShell の PATH では Git Bash が先に当たりますが、WSL の `bash.exe` も PATH にあるので、順序に依存します。環境が違うときは `bash -c 'uname -s'` が `MINGW` で始まることを確かめます。
- 環境変数 `GH_TOKEN` が fine-grained PAT のままだと、Copilot CLI は `Authentication failed` で落ちます。Copilot CLI は、環境変数の token（`COPILOT_GITHUB_TOKEN`、`GH_TOKEN`、`GITHUB_TOKEN` の順）を、`/login` で保存した資格情報より先に使います。エラー文は、fine-grained PAT の `Copilot Requests` 権限を求めていて、PAT の権限は直接確かめていませんが、`GH_TOKEN` を外すと通ることから、その PAT がこの権限を持たないと推定しています。`gh` の認証には使えるので、PAT は変えず、`env -u GH_TOKEN copilot …` で外して実行し、`/login` で入った資格情報を使います。外す手間を避けるなら、Copilot 専用の token を `COPILOT_GITHUB_TOKEN` に置く手もあります（`GH_TOKEN` より優先されます）。
- 非対話の実行（`copilot -p …`）では、権限の確認に答える人がいないので、許可していないツールは拒否されます。読み取りだけなら `--allow-tool='read'` で足ります。シェルは `--allow-tool='shell'` では拒否され（ツール名が `powershell` のため）、`--allow-all-tools` で動きます。後者はシェルを無制限に許すので、使い捨ての作業ディレクトリで、実行するコマンドを指示に書いたときだけ使います。
- 未実測: `subagent-driven-development`（Superpowers のプラグイン導入が要る）。確かめるまで、Copilot CLI では plan を inline で実行します。

## 設計の記録

要件・画面設計・IAM ポリシーの設計判断の正本は `docs/design/` にあります（案内は `docs/design/README.md`）。変更は、それを必要とする作業と同じ PR で更新します。

| ファイル | 内容 |
|---|---|
| `docs/design/requirements.md` | 要件（FR / NFR / 制約 / 前提 / 未解決事項） |
| `docs/design/mockups.md` | 5 画面の設計と各画面の 5 状態 |
| `docs/design/interaction-spec.md` | インタラクションとコンポーネント仕様 |
| `docs/design/design-system-mapping.md` | 画面とコンポーネントの Cloudscape 部品への対応 |
| `docs/design/iam-policy-design-note.md` | IAM ポリシーの設計と、最小権限が成立しない理由 |
| `docs/design/cicd-pipeline.md`・`cd-config.md` | CI ロールの権限、plan の赤信号、CD の決定事項 |
| `docs/design/deployment-strategy.md`・`rollback-runbook.md` | 反映の戦略と、ロールバックの手順 |
| `docs/design/one-time-migrations.md` | 過去のデプロイを更新するときだけ要る、一度きりの移行手順 |
| `packages/api/TABLE-DESIGN.md` | DynamoDB の状態テーブルと申請テーブルのキー設計とアクセスパターン |

OSS 公開前に行ったセキュリティ点検の記録（観点・方法・発見・対処）は `docs/security-review.md` にあります。塞いである攻撃経路が列挙してあるので、認証・認可・IAM ポリシー・配信ヘッダに触れる変更の前に読んでください。脆弱性の報告窓口は `SECURITY.ja.md`（英語版は `SECURITY.md`）です。

設計書と実装計画は `docs/superpowers/specs/` と `docs/superpowers/plans/` に置きます（案内は `docs/superpowers/README.md`）。2026-09-23 より前は AI-DLC で開発しており、その経緯は旧リポジトリの `aidlc/` に凍結してあります。この木には持ち越していません。
