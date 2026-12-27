#!/usr/bin/env bash
#
# rolust-env.sh の回帰テスト。偽の aws・terraform・npm・curl を使い、AWS には接続しない。
set -uo pipefail

HERE=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
PASSED=0
FAILED=0

# --- 偽のコマンド ------------------------------------------------------------
mkdir -p "$TMP/bin"
cat >"$TMP/bin/aws" <<'AWS'
#!/usr/bin/env bash
case "$1 $2" in
  "sts get-caller-identity") printf '%s\n' "${FAKE_ACCOUNT:-111122223333}" ;;
  "ssm get-parameter") printf '%s\n' "${FAKE_END_AT:-1970-01-01T00:00:00Z}" ;;
  "cloudfront create-invalidation") printf 'INV\n' ;;
  "cloudfront wait") ;;
  "lambda get-function-configuration") printf 'cognito\n' ;;
  "lambda invoke")
    for last; do :; done
    ok='{"statusCode":200,"body":"{\"permission\":\"none\"}"}'
    printf '%s' "${FAKE_ME:-$ok}" >"$last"
    ;;
  *) echo "unexpected aws: $*" >&2; exit 9 ;;
esac
AWS
cat >"$TMP/bin/terraform" <<'TF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$FAKE_LOG"
shift # -chdir=infra
case "$1" in
  init)
    mkdir -p "$TF_DATA_DIR"
    printf '{"backend":{"config":{"key":"%s","bucket":"%s"}}}\n' "${FAKE_STATE_KEY:-prod/terraform.tfstate}" "bucket-a" >"$TF_DATA_DIR/terraform.tfstate"
    ;;
  plan)
    for a; do case "$a" in -out=*) echo plan >"${a#-out=}" ;; esac; done
    echo "Plan: 1 to add, 0 to change, 0 to destroy."
    ;;
  show)
    printf '{"variables":{"project_name":{"value":"%s"},"trial_enabled":{"value":%s},"trial_end_at_parameter_name":{"value":"/x/end-at"}},"resource_changes":[]}\n' \
      "${FAKE_PROJECT:-rolust}" "${FAKE_TRIAL:-false}"
    ;;
  apply) exit "${FAKE_APPLY_EXIT:-0}" ;;
  output) printf 'https://example.com\n' ;;
esac
TF
printf '#!/usr/bin/env bash\nexit 0\n' >"$TMP/bin/npm"
printf '#!/usr/bin/env bash\nfor last; do :; done\ncase "$last" in */api/me) printf 401 ;; *) printf 302 ;; esac\n' >"$TMP/bin/curl"
chmod +x "$TMP/bin/"*
export PATH="$TMP/bin:$PATH" FAKE_LOG="$TMP/terraform.log"

# --- 合成リポジトリ ----------------------------------------------------------
REPO="$TMP/repo"
mkdir -p "$REPO/infra" "$REPO/scripts/deploy" "$REPO/.github/scripts" "$REPO/packages/api/dist"
cp "$HERE/rolust-env.sh" "$REPO/scripts/deploy/"
printf '#!/usr/bin/env bash\nexit "${FAKE_GUARD_EXIT:-0}"\n' >"$REPO/.github/scripts/plan-guard.sh"
chmod +x "$REPO/.github/scripts/plan-guard.sh"
printf '.local/\ndist/\n*.tfvars\n' >"$REPO/.gitignore"
echo a >"$REPO/infra/main.tf"
echo built >"$REPO/packages/api/dist/index.js"
(
  cd "$REPO" && git init -q && git add -A &&
    git -c core.hooksPath=/dev/null -c user.name=t -c user.email=user@example.com commit -qm init
)
make_env() { # 名前 trial
  local d="$REPO/.local/env/$1"
  mkdir -p "$d"
  cat >"$d/env" <<ENV
export AWS_PROFILE=$1-profile
export AWS_REGION=ap-northeast-1
export ROLUST_EXPECTED_ACCOUNT_ID=111122223333
export ROLUST_EXPECTED_STATE_KEY=prod/terraform.tfstate
export ROLUST_EXPECTED_PROJECT_NAME=rolust
export ROLUST_EXPECTED_TRIAL_ENABLED=$2
ENV
  printf 'bucket = "bucket-a"\nkey = "prod/terraform.tfstate"\n' >"$d/backend.hcl"
  echo 'project_name = "rolust"' >"$d/terraform.tfvars"
}
make_env prod false
make_env trial true

run() { "$REPO/scripts/deploy/rolust-env.sh" "$@"; }
expect() { # 名前 期待する終了(0/1) 出力に含む語 コマンド...
  local name=$1 want=$2 text=$3 out rc
  shift 3
  out=$("$@" 2>&1)
  rc=$?
  [ "$rc" -ne 0 ] && rc=1
  if [ "$rc" = "$want" ] && [[ "$out" == *"$text"* ]]; then
    echo "PASS  $name"
    PASSED=$((PASSED + 1))
  else
    echo "FAIL  $name（終了 $rc / 期待 $want / 期待する語 $text）"
    printf '%s\n' "$out" | tail -5
    FAILED=$((FAILED + 1))
  fi
}
applied() { grep -c ' apply ' "$FAKE_LOG"; }

expect "環境名が無ければ止まる" 1 "使い方" run
expect "知らない環境は止まる" 1 "設定が無い" run nowhere plan
expect "環境名にパスを書けない" 1 "環境名" run ../prod plan
expect "plan が無ければ apply しない" 1 "plan が無い" run prod apply
expect "アカウントが違えば止まる" 1 "アカウント" env FAKE_ACCOUNT=999988887777 "$REPO/scripts/deploy/rolust-env.sh" prod plan
expect "state の場所が違えば止まる" 1 "state" env FAKE_STATE_KEY=other/terraform.tfstate "$REPO/scripts/deploy/rolust-env.sh" prod plan
expect "プロジェクト名が違えば止まる" 1 "project_name" env FAKE_PROJECT=other "$REPO/scripts/deploy/rolust-env.sh" prod plan
expect "本番で試用期限の判定が有効なら止まる" 1 "trial_enabled" env FAKE_TRIAL=true "$REPO/scripts/deploy/rolust-env.sh" prod plan
expect "試用環境で試用期限の判定が無効なら止まる" 1 "trial_enabled" run trial plan
expect "plan-guard の赤信号で止まる" 1 "plan-guard" env FAKE_GUARD_EXIT=1 "$REPO/scripts/deploy/rolust-env.sh" prod plan
expect "止まった plan は残らない" 1 "plan が無い" run prod apply
echo 'x = 1' >"$REPO/infra/terraform.tfvars"
expect "infra/ に自動で読まれる変数があれば止まる" 1 "terraform.tfvars" run prod plan
rm "$REPO/infra/terraform.tfvars"
expect "TF_VAR_ があれば止まる" 1 "TF_VAR_" env TF_VAR_trial_enabled=true "$REPO/scripts/deploy/rolust-env.sh" prod plan
echo b >>"$REPO/infra/main.tf"
expect "コミットしていない変更があれば止まる" 1 "コミット" run prod plan
git -C "$REPO" checkout -q -- infra/main.tf

expect "正しい設定なら plan できる" 0 "apply" run prod plan
expect "別の環境は、その plan を使えない" 1 "plan が無い" run trial apply
mkdir -p "$REPO/.local/env/trial/plan"
cp "$REPO/.local/env/prod/plan/"* "$REPO/.local/env/trial/plan/"
expect "写してきた別の環境の plan を反映しない" 1 "別の環境" run trial apply
rm -rf "$REPO/.local/env/trial/plan"
echo changed >"$REPO/packages/api/dist/index.js"
expect "plan の後に成果物が変われば止まる" 1 "変わった" run prod apply
echo built >"$REPO/packages/api/dist/index.js"
[ "$(applied)" = 0 ] && echo "PASS  ここまで一度も apply していない" && PASSED=$((PASSED + 1)) || { echo "FAIL  apply された"; FAILED=$((FAILED + 1)); }

expect "同じ状態なら反映し、動作を確かめる" 0 "確認できた" run prod apply
expect "反映した plan は残らない" 1 "plan が無い" run prod apply

export FAKE_TRIAL=true
expect "試用環境の plan" 0 "apply" run trial plan
expect "試用中の利用者がいれば止まる" 1 "試用中" env FAKE_END_AT=2999-01-01T00:00:00Z "$REPO/scripts/deploy/rolust-env.sh" trial apply
expect "試用期限を読めなければ止まる" 1 "試用" env FAKE_END_AT=broken "$REPO/scripts/deploy/rolust-env.sh" trial apply
expect "了承を示せば、試用中でも反映できる" 0 "確認できた" env FAKE_END_AT=2999-01-01T00:00:00Z "$REPO/scripts/deploy/rolust-env.sh" trial apply --allow-active-trial
EXPIRED='{"statusCode":403,"body":"{\"code\":\"TrialExpired\"}"}'
expect "試用環境は、試用中でなければ API の期限切れが正常" 0 "確認できた" env FAKE_ME="$EXPIRED" "$REPO/scripts/deploy/rolust-env.sh" trial verify
unset FAKE_TRIAL
expect "本番の API が期限切れを返せば失敗にする" 1 "TrialExpired" env FAKE_ME="$EXPIRED" "$REPO/scripts/deploy/rolust-env.sh" prod verify
run prod plan >/dev/null 2>&1
expect "apply が失敗したら失敗にする" 1 "失敗" env FAKE_APPLY_EXIT=1 "$REPO/scripts/deploy/rolust-env.sh" prod apply

echo "パス $PASSED / 失敗 $FAILED"
[ "$FAILED" = 0 ]
