# rolust 試用サイト Implementation Plan（Issue #301）

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** dev3-admin の専用試用環境を、同時試用者1人・3日間の期限・専用 IAM 資源・終了後初期化で安全に運用できるようにする。

**Architecture:** 試用者ごとのデータ名前空間は追加せず、専用環境全体に1つの `trial_end_at` を持たせる。API Lambda の共通入口で期限を検証し、期限切れや設定取得失敗時は業務処理を許可しない。申込み・承認・ユーザー作成・終了処理は、実値を含まない運用手順と AWS CLI シェルスクリプトで補助する。

**Tech Stack:** TypeScript、AWS Lambda、AWS SDK for JavaScript、SSM Parameter Store、Terraform、AWS CLI、Vitest、Bash。

**Spec:** `docs/superpowers/specs/2026-12-21-trial-site-design.md`

**Issue:** #301

## Global Constraints

- 試用期間は開始から3日間とする。
- 同時試用者数は1人とする。
- Cognito ユーザー名にメールアドレスを使わない。
- 試用対象は dev3-admin の試用専用 IAM ユーザー／ロールだけとする。
- `trial_end_at` は専用環境全体で1つだけ持つ。
- SSM パラメータ、AWS プロファイル、アカウント ID、実 URL、個人情報、認証情報をリポジトリへ書かない。
- 期限情報を取得できない場合は、試用 API を許可しない。
- API Gateway の直 URL、CloudFront、Cognito の既存の防御経路を変更しない。

## Review Focus

- **期限境界:** `now == trial_end_at` は期限切れとして拒否する。Task 1 の境界値テストで固定する。
- **不正な期限値:** 空文字、形式不正、過去日時は許可しない。Task 1 の設定解析テストで固定する。
- **SSM 障害:** SSM が読めないときに業務 API を通さない。Task 2 のハンドラテストで固定する。
- **全 Lambda 経路:** crud・diff・apply のどれも期限チェックを迂回できない。Task 2 の各ハンドラテストで固定する。
- **初期化失敗:** DynamoDB または IAM の復元確認に失敗した場合、次の試用を開始しない。Task 4 の運用手順とスクリプトの終了コードで固定する。

---

### Task 1: 試用期限の設定取得と判定

**Files:**
- Create: `packages/api/src/trial-expiry.ts`
- Test: `packages/api/src/trial-expiry.test.ts`
- Modify: `packages/core/src/messages/types.ts`
- Modify: `packages/core/src/messages/ja.ts`
- Modify: `packages/core/src/messages/en.ts`
- Test: `packages/core/src/messages/messages.test.ts`
- Modify: `infra/variables.tf`
- Modify: `infra/lambda.tf`

**Interfaces:**
- Consumes: SSM Parameter Store の `String` パラメータ名を環境変数から取得する。
- Produces: `loadTrialEndAt(): Promise<Date>` と `assertTrialActive(now: Date, trialEndAt: Date): void`。期限切れは `TrialExpiredError`、設定不正または取得失敗は明示的な設定エラーとして扱う。

- [ ] **Step 1: 期限判定の失敗テストを書く**

  `trial-end-at` が未来なら通過し、同時刻・過去・不正な Date なら `TrialExpiredError` または設定エラーになるテストを書く。

- [ ] **Step 2: テストを実行して失敗を確認する**

  Run: `npm exec vitest run packages/api/src/trial-expiry.test.ts packages/api/src/config.test.ts`

  Expected: 新しい関数またはエラー型が未定義で FAIL。

- [ ] **Step 3: `trial-expiry.ts` に SSM 取得と判定を実装する**

  AWS SDK の既存クライアント生成パターンを再利用し、パラメータ値を UTC の ISO 8601 として厳密に解析する。設定取得失敗を成功扱いにしない。

- [ ] **Step 4: Lambda 設定値を Terraform から渡す**

  `infra/variables.tf` に試用期限パラメータ名の変数を追加し、`infra/lambda.tf` の API Lambda に環境変数として渡す。SSM パラメータ ARN に対する `ssm:GetParameter` のみを API Lambda 実行ロールへ付与する。期限値自体は Terraform が固定管理せず、運用スクリプトが更新できる構成にする。

- [ ] **Step 5: テストを実行して成功を確認する**

  Run: `npm exec vitest run packages/api/src/trial-expiry.test.ts packages/api/src/config.test.ts packages/core/src/messages/messages.test.ts`

  Expected: PASS。

- [ ] **Step 6: コミットする**

  ```bash
  git add packages/api/src/trial-expiry.ts packages/api/src/trial-expiry.test.ts packages/core/src/messages/types.ts packages/core/src/messages/ja.ts packages/core/src/messages/en.ts packages/core/src/messages/messages.test.ts infra/variables.tf infra/lambda.tf
  git commit -m "feat: add trial expiry configuration"
  ```

### Task 2: 全 API Lambda への期限チェック適用

**Files:**
- Modify: `packages/api/src/http.ts`
- Create: `packages/api/src/http.trial.test.ts`
- Modify: `packages/api/src/trial-expiry.ts`
- Modify: `infra/variables.tf`
- Modify: `infra/lambda.tf`
- Test: `packages/api/src/http.permission.test.ts`

**Interfaces:**
- Consumes: Task 1 の `loadTrialEndAt()`、`assertTrialActive()`、`TrialExpiredError`。
- Produces: 期限切れ時に全 API が同じ `403` の試用期限切れ応答を返し、期限チェック後だけ既存の認証・権限・業務処理へ進む。

- [ ] **Step 1: 共通 HTTP 入口の期限切れテストを書く**

  共通 `createHandler` に対して、期限切れ時にルートハンドラを呼ばず、同じ拒否応答になることをテストする。共通入口を使う crud・diff・apply 全てへ適用されることを、既存の権限テストと合わせて確認する。

- [ ] **Step 2: テストを実行して失敗を確認する**

  Run: `npm exec vitest run packages/api/src/http.trial.test.ts`

  Expected: 期限切れリクエストが従来どおり業務処理へ進み、FAIL。

- [ ] **Step 3: `createHandler` のルート入口へ期限チェックを追加する**

  `actor.ts` の既存の認証主体抽出と責務が混ざらないよう、期限判定は専用モジュールへ閉じ込める。`trial_enabled=false` の通常環境は従来どおり通し、試用モードでは期限設定の取得失敗も拒否する。期限切れは `403`、設定取得失敗は `503` にする。

- [ ] **Step 4: テストを実行して成功を確認する**

  Run: `npm exec vitest run packages/api/src/http.trial.test.ts packages/api/src/http.permission.test.ts`

  Expected: PASS。

- [ ] **Step 5: 型チェックと lint を実行する**

  Run: `npm run typecheck`、`npm run lint`

  Expected: PASS。

- [ ] **Step 6: コミットする**

  ```bash
  git add packages/api/src/http.ts packages/api/src/http.trial.test.ts packages/api/src/trial-expiry.ts infra/variables.tf infra/lambda.tf
  git commit -m "feat: block expired trial API requests" -m "Issue: #301"
  ```

### Task 3: 試用用 IAM 資源と専用環境の Terraform 設定

**Files:**
- Modify: `infra/variables.tf`
- Modify: `infra/lambda.tf`
- Modify: 試用環境の IAM 定義を置く既存 Terraform ファイル
- Test: `infra` の Terraform 検証と既存 plan-guard
- Test: `.github/scripts/plan-guard.test.sh`（新しい不変条件が必要な場合のみ）

**Interfaces:**
- Consumes: Task 1 の SSM パラメータ名と API Lambda の権限。
- Produces: 試用環境が実運用資源を参照せず、許可対象アカウントと試用専用 IAM 資源だけを扱う Terraform 構成。

- [ ] **Step 1: 試用対象の境界を Terraform の入力として明示する**

  対象アカウント、管理タグ、試用専用 IAM ユーザー／ロール ARN または命名規則を実値なしの変数で表現する。試用者が変更できる入力にはしない。

- [ ] **Step 2: IAM ポリシーの回帰検査を追加する**

  API Lambda に試用対象外の IAM 操作、タグ付与、Rolust 自身の実行ロール操作、任意アカウントへの AssumeRole が入らないことを検査する。

- [ ] **Step 3: Terraform 検証を実行する**

  Run: `(cd infra && terraform fmt -check -recursive && terraform init -backend=false && terraform validate)`

  Expected: PASS。

- [ ] **Step 4: コミットする**

  ```bash
  git add infra .github/scripts/plan-guard.test.sh
  git commit -m "feat: constrain trial environment IAM resources"
  ```

### Task 4: 試用開始・終了・初期化の運用スクリプト

**Files:**
- Create: `scripts/trial-site/create-trial-user.sh`
- Create: `scripts/trial-site/reset-trial-site.sh`
- Create: `scripts/trial-site/lib/common.sh`
- Create: `scripts/trial-site/test.sh`
- Create: `docs/operations/trial-site.md`
- Create: `docs/operations/en/trial-site.md`
- Create: `docs/operations/trial-site-form.md`

**Interfaces:**
- Consumes: `AWS_PROFILE`、`AWS_REGION`、Cognito User Pool ID、試用期限パラメータ名、試用対象 ARN／タグを環境変数または引数で受け取る。
- Produces: `create-trial-user.sh` は同時試用中なら停止し、ランダムな試用 ID で Cognito ユーザーを作成し、3日後の `trial_end_at` を SSM に設定する。`reset-trial-site.sh` は Cognito、DynamoDB、IAM の初期化確認を順に行い、失敗時は非0で終了して次の試用を開始できない状態を明示する。

- [ ] **Step 1: 同時試用・アカウント誤り・必須値不足の回帰テストを書く**

  `test.sh` で、既存の期限が未来なら作成を拒否し、必須環境変数不足と STS のアカウント不一致で停止し、ダミーの AWS CLI で成功経路を検査する。

- [ ] **Step 2: テストを実行して失敗を確認する**

  Run: `bash scripts/trial-site/test.sh`

  Expected: スクリプト未作成のため FAIL。

- [ ] **Step 3: 共通シェル関数を実装する**

  AWS CLI のプロファイル・リージョン・期待アカウント・実値を含まないパラメータ名の検証、STS 身元確認、エラー終了を共通化する。Windows Git Bash のパス変換を避ける必要がある引数には既存規約を適用する。

- [ ] **Step 4: `create-trial-user.sh` を実装する**

  未来の `trial_end_at` がある場合は停止し、ランダムな Cognito ユーザー名を生成する。メールアドレスをユーザー名にせず、Cognito の招待機能で初期パスワード設定を促す。成功時に開始日時・終了日時・試用 ID だけを出力し、メールアドレスやパスワードをログへ出さない。

- [ ] **Step 5: `reset-trial-site.sh` を実装する**

  Cognito ユーザーの無効化・削除、SSM の期限無効化、試用専用 DynamoDB レコードの削除、Assignment と IAM 信頼ポリシーの基準状態復元を行う。各段階の件数・状態だけを出力し、途中失敗時は次の試用を許可しない。

- [ ] **Step 6: スクリプトテストを実行して成功を確認する**

  Run: `bash scripts/trial-site/test.sh`

  Expected: PASS。

- [ ] **Step 7: 運用手順書を書く**

  `docs/operations/trial-site.md` に、申込み確認、承認、試用枠の確保、ユーザー作成、連絡、3日後の失効、初期化、初期化失敗時の停止、同時試用者1人の確認を記載する。実アカウント ID、実 URL、メールアドレス、パスワード、SSM の実値は記載しない。

- [ ] **Step 8: 英語版とフォーム仕様を作成する**

  `docs/operations/en/trial-site.md` に日本語手順と同じ構造の英語版を作成する。`docs/operations/trial-site-form.md` には、Google Forms または Microsoft Forms に転記できる日英併記のフォームタイトル、説明、設問、選択肢、同意文、送信後メッセージ、承認・却下・開始・終了の案内文を記載する。フォームでは AWS アカウント ID、認証情報、パスワードを収集しない。

- [ ] **Step 9: シェルスクリプトの実行権限を確認する**

  Run: `git update-index --chmod=+x scripts/trial-site/*.sh`、`git ls-files -s scripts/trial-site/*.sh`

  Expected: スクリプトが `100755` で記録される。

- [ ] **Step 10: コミットする**

  ```bash
  git add scripts/trial-site docs/operations/trial-site.md docs/operations/en/trial-site.md docs/operations/trial-site-form.md
  git commit -m "docs: add trial site operations"
  ```

### Task 5: 変更全体の検証と設計書・変更履歴の反映

**Files:**
- Modify: `docs/superpowers/specs/2026-12-21-trial-site-design.md`
- Modify: `CHANGELOG.md`
- Modify: `docs/guide/operations.md`（利用者向け通常運用から試用サイトへ導線が必要な場合のみ）

- [ ] **Step 1: API・Terraform・運用スクリプトの対象テストを実行する**

  Run: `npm exec vitest run packages/api/src/trial-expiry.test.ts packages/api/src/config.test.ts packages/api/src/lambda`、`npm run typecheck`、`npm run lint`、`bash scripts/trial-site/test.sh`、`(cd infra && terraform fmt -check -recursive && terraform init -backend=false && terraform validate)`

  Expected: すべて PASS。

- [ ] **Step 2: 実値混入検査を実行する**

  Run: `bash .github/scripts/protected-values-guard.sh`

  Expected: PASS。検出時は実値をダミー値または環境変数入力へ移す。

- [ ] **Step 3: CHANGELOG の未リリース節へ利用者影響を追記する**

  試用サイトの提供、3日間の期限、同時利用者1人、対象資源の制限を利用者向けに記載する。追加の更新作業がある場合だけ「更新時にやること」へ追記する。

- [ ] **Step 4: 差分と改行を確認する**

  Run: `git diff --check`、`git diff --stat`、`git diff --numstat`

  Expected: 意図したファイルだけが変更され、改行だけの大量差分がない。

- [ ] **Step 5: コミットする**

  ```bash
  git add docs/superpowers/specs/2026-12-21-trial-site-design.md CHANGELOG.md docs/guide/operations.md
  git commit -m "docs: document trial site release behavior"
  ```

