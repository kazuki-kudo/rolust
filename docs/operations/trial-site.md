# rolust 試用サイト運用手順（Issue #301）

## 目的と前提

この手順は、dev3-admin に構築した**試用専用環境**を運用するためのものです。

- 試用期間は開始から3日間
- 同時試用者は1人
- 前の試用の初期化が完了してから、IDトークンの有効期間24時間が過ぎるまで次の試用を開始しない
- 対象は試用専用の IAM ユーザー／ロールだけ
- IAM ユーザー／ロールは固定資源として使い回し、試用終了後は信頼ポリシーを deny-all に戻す
- 試用終了後に Cognito、Rolust の Assignment、申請記録を初期化する
- CloudWatch Logs は監査記録の初期化対象にせず、障害調査用に保持する
- 実運用アカウント、実運用ロール、実データは対象にしない

現在の rolust は試用者単位のデータ名前空間を持たないため、同時試用者を増やしてはいけません。

## リポジトリに置かない値

次の値は公開リポジトリへ書かず、運用者のパスワード管理ツールまたは gitignore 済みの `.local/` に保管します。

- AWS アカウント ID
- AWS プロファイル名
- Cognito ユーザープール ID
- IAM ロール名
- 実際の試用サイト URL
- 申込者のメールアドレス
- Cognito の一時パスワード

`trial_end_at` の実値は SSM Parameter Store に保存します。

Cognito の招待メールには、非公開の Terraform 変数 `cognito_invite_site_url` で指定した試用サイト URLを記載します。公開リポジトリの tfvars 雛形には実 URLを書きません。招待本文にはユーザー名・一時パスワード・初回パスワード変更の案内も含めます。

## 初回の環境構築

試用専用の Terraform 設定で、次を指定します。

```hcl
trial_enabled               = true
trial_end_at_parameter_name = "/rolust/trial/end-at"
auth_mode                   = "cognito"
```

試用専用 IAM ロールには既存の管理タグを付け、`allowed_account_ids` には試用対象アカウントだけを設定します。試用アカウントには試用対象以外の管理タグ付きロールを置きません。試用サイト自身の実行ロールには管理タグを付けません。

試用用 IAM ユーザー20件と IAM ロール10件は固定資源として作成し、Rolust に登録した状態を初期状態とします。初期状態のマトリックス（Assignment）は空にします。ロールの初期信頼ポリシーは、`sts:AssumeRole` を許可する主体が無い deny-all とします。各ロールを `TRIAL_ROLE_NAMES` に列挙し、各ロールの deny-all ポリシーを `TRIAL_BASELINE_DIR/<role-name>.json` に保存します。IAM ユーザー、ロール、ロールの権限ポリシーはリセット時に削除しません。

Terraform 適用後、SSM の `trial_end_at` は期限切れの初期値になっています。試用ユーザー作成スクリプトが開始時刻から3日後へ更新します。

反映には `./scripts/deploy/rolust-env.sh <環境名> plan`・`apply` を使います。試用中の利用者がいる間は、`apply` が止まります。設定の置き場所は `docs/development.md` の「反映（メンテナー）」にあります。

## 申込みの確認

1. Forms の回答を確認する。
2. 利用目的、希望開始日、同意欄を確認する。
3. 実運用資源を操作する目的でないことを確認する。
4. 既存の試用が終了し、初期化済みであることを確認する。
5. 承認する場合だけ、試用ユーザーを作成する。

申込者のメールアドレスを Cognito ユーザー名に使ってはいけません。

## 試用ユーザーの作成

運用者の Git Bash で、必要な環境変数を設定します。実値は `.local/` などから読み込み、ここへ直接書かないでください。

```bash
export AWS_PROFILE=<operator-profile>
export AWS_REGION=<trial-region>
export TRIAL_EXPECTED_ACCOUNT_ID=<trial-account-id>
export TRIAL_USER_POOL_ID=<trial-user-pool-id>
export TRIAL_END_AT_PARAMETER=/rolust/trial/end-at
export TRIAL_BASELINE_DIR=<private-baseline-directory>
export TRIAL_STATE_TABLE=<trial-state-table>
export TRIAL_CHANGE_REQUEST_TABLE=<trial-change-request-table>
export TRIAL_ROLE_NAMES=<all-reusable-trial-role-names-comma-separated>
```

次のコマンドを実行し、プロンプトへ申込者のメールアドレスを入力します。

```bash
bash scripts/trial-site/create-trial-user.sh
```

スクリプトは次を行います。

- STS で対象 AWS アカウントを確認する
- 既存の試用期限が未来なら停止する
- 前回の初期化の完了から24時間が過ぎていなければ停止する
- IAM の基準信頼ポリシーを、まだ保存されていなければ退避する
- `trial-` で始まるランダムな Cognito ユーザー名を作成する
- Cognito の招待メールを送信する
- SSM の試用期限を開始時刻から3日後に設定する

出力された試用 ID と終了日時を、運用者だけが見られる記録へ保存します。メールアドレス、パスワード、AWS の実値をログや Issue に貼り付けないでください。

## 試用終了と初期化

終了日時を過ぎたら、または次の試用を開始する前に、次を実行します。

```bash
bash scripts/trial-site/reset-trial-site.sh
```

スクリプトは次を行います。

- SSM の試用期限を過去へ戻し、新しい API 操作を止める
- `trial-` で始まる Cognito ユーザーを削除する
- 試用専用状態テーブルの Assignment だけを削除し、ユーザー・ロールの登録情報とプール設定は残す
- 申請テーブルを空にする。これが Rolust の監査記録・未反映申請の初期化にあたる
- `TRIAL_ROLE_NAMES` に列挙した全ロールへ、保存済みの deny-all 信頼ポリシーを設定する
- IAM ユーザー、IAM ロール、権限ポリシー、CloudWatch Logs は削除しない
- 全手順が成功したときだけ、完了時刻を SSM の試用期限に記録し、次の試用を許可するマーカーを作成する

次の試用は、完了時刻から24時間後に開始できます。スクリプトは、開始できる時刻を `next_trial_available_at` に出力します。ユーザーを削除するまでは新しい ID トークンを取得できるため、試用の終了日時ではなく初期化の完了時刻から数えます。初期化をやり直すと、待機もやり直しになります。環境構築の直後に初期化した場合も、最初の試用まで24時間待ちます。

途中で失敗した場合は、次の試用を開始してはいけません。マーカーが作成されないため、失敗した段階を記録し、対象 AWS アカウントと対象資源を確認してから再実行します。

## 次の試用を開始する

リセット成功後は IAM 資源も Rolust のユーザー・ロール登録も作り直しません。次の順で再利用します。

1. `next_trial_available_at` の時刻を過ぎてから、`create-trial-user.sh` で新しい Cognito 試用ユーザーを作成する。
2. 試用ユーザーでログインする。
3. Rolust のユーザー一覧・ロール一覧が初期状態（ユーザー20件・ロール10件）であることを確認する。
4. 信頼ポリシーは deny-all のため、Assignment／マトリックスが0件であることを確認する。

## フォームと連絡文

日英併記のフォーム項目、同意文、承認・却下・開始・終了の案内文は `docs/operations/trial-site-form.md` にあります。Google Forms または Microsoft Forms へ転記するときも、AWS アカウント ID、認証情報、パスワードを質問に含めないでください。

## 回帰確認

```bash
bash scripts/trial-site/test.sh
```

AWS CLI の実アカウントへ接続せず、スクリプトの構文と同時試用の拒否・初期化後24時間の待機・初期化の失敗・作成成功の基本経路を確認します。CI の `release-artifacts` ジョブでも実行します。
