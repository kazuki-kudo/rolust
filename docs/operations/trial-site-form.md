# 試用サイト申込みフォーム仕様 / Trial Site Application Form

公開サービスは Google Forms とする。1つのフォームに日本語と英語を併記し、フォームを分けない。

Google Forms の公開設定は次のとおりとする。

- 回答者を組織内に限定しない（Google アカウントへのログインを要求しない）。
- Google アカウントのメールアドレスを自動収集しない。連絡先メールアドレスは設問 1 で取得する。
- 回答の編集は許可しない。
- 回答の概要と回答データはフォーム管理者だけが閲覧する。
- 公開後の回答 URL は、`README.ja.md`・`README.md` の「試す」の節に載せる（Issue #311 により 2026-12-27 訂正。訂正前は、README には実値をコミットせず、運用者が管理する公開ページへ設定するとしていた）。編集用の URL（末尾が `/edit`）は載せない。
- README は Release の tarball にも入り、配布済みの版は書き換えられない。受付を止めるときは URL を変えず、フォーム側で回答の受付を止める。

## フォームのタイトル / Form title

**rolust 試用サイト申込み / rolust Trial Site Application**

## 説明文 / Description

### 日本語

rolust の試用サイトを3日間利用できます。現在は同時試用者を1人に制限しています。試用環境では試用専用の AWS IAM ユーザー／ロールだけを扱い、試用終了後にデータと設定を初期化します。実運用アカウントや実運用データは利用できません。

申込み内容を確認してから、承認した方へ Cognito の招待メールを送ります。申込み時に AWS の認証情報、パスワード、AWS アカウント ID は入力しないでください。

### English

You can use the rolust trial site for three days. Only one trial user is allowed at a time. The trial environment contains trial-only AWS IAM users and roles, and its data and settings are reset after the trial. Production accounts and production data are not available.

We review each application and send a Cognito invitation email only after approval. Do not enter AWS credentials, passwords, or AWS account IDs in this form.

## 設問 / Questions

### 1. 連絡先メールアドレス / Contact email address

- 型 / Type: short answer
- 必須 / Required: yes
- 説明 / Help: 承認された場合の招待先です。 / This address receives the invitation if approved.

### 2. 利用条件への同意 / Agreement to the trial terms

- 型 / Type: checkbox
- 必須 / Required: yes
- 選択肢 / Option:
  - `3日間の試用、同時利用者1人、試用専用 IAM 資源のみの利用、試用終了後のデータ・設定初期化に同意します。 / I agree to the three-day trial, the one-user concurrency limit, trial-only IAM resources, and reset of data and settings after the trial.`

## 送信後メッセージ / Confirmation message

### 日本語

申込みを受け付けました。内容を確認し、承認した場合は指定されたメールアドレスへ試用開始の案内を送ります。

### English

Your application has been received. We will review it and send trial-start instructions to the specified email address if it is approved.

## 承認メール / Approval email

これは Google Forms の設定項目ではありません。フォームの回答を確認して承認した後、運用者が申込者のメールアドレスへ手動で送信するメール文面です。

Google Forms から自動送信する設定は行いません。以下の文面をメール本文へコピーして使用します。

### 日本語

rolust 試用サイトの利用を承認しました。Cognito から届く招待メールの案内に従って初回パスワードを設定してください。試用期間は案内した開始時刻から3日間です。試用専用の IAM 資源だけを使用し、実運用の資源や認証情報は入力しないでください。

### English

Your rolust trial application has been approved. Follow the Cognito invitation email to set your initial password. The trial lasts three days from the start time in this message. Use trial-only IAM resources and never enter production resources or credentials.

## 却下メール / Rejection email

これも Google Forms の設定項目ではなく、申込みを承認しない場合に運用者が手動で送信するメール文面です。

### 日本語

今回は試用サイトの利用を承認できませんでした。申込み内容または試用枠の状況について、必要に応じて改めてご案内します。

### English

We could not approve this trial application at this time. We will contact you again if further information or a later trial slot is available.

## 終了案内 / End-of-trial message

試用終了時に運用者が手動で送信するメール文面です。Google Forms からは送信しません。

### 日本語

試用期間が終了しました。試用アカウントは無効化され、試用環境のデータと設定は初期化されます。

### English

Your trial period has ended. The trial account has been disabled, and the trial environment data and settings will be reset.
