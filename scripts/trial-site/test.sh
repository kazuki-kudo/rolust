#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
ROOT_DIR=$(cd -- "$SCRIPT_DIR/../.." && pwd)
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

bash -n "$SCRIPT_DIR/create-trial-user.sh"
bash -n "$SCRIPT_DIR/reset-trial-site.sh"
bash -n "$SCRIPT_DIR/lib/common.sh"

cat >"$TMP_DIR/aws" <<'AWS'
#!/usr/bin/env bash
set -euo pipefail
case "$1 $2" in
  "sts get-caller-identity")
    printf '%s\n' "${FAKE_ACCOUNT_ID:-111122223333}"
    ;;
  "ssm get-parameter")
    printf '%s\n' "${FAKE_TRIAL_END_AT:-1970-01-01T00:00:00Z}"
    ;;
  "cognito-idp admin-create-user"|"cognito-idp admin-add-user-to-group"|"ssm put-parameter")
    printf '%s\n' "${FAKE_AWS_LOG:-}" >>"${FAKE_LOG:?}"
    ;;
  "cognito-idp list-users")
    printf '\n'
    ;;
  "dynamodb scan")
    if [[ "$*" == *"--filter-expression"* ]]; then
      printf '%s\n' '{"Items":[{"pk":{"S":"POOL#sample"},"sk":{"S":"ASSIGN#user#role"}}]}'
    else
      printf '%s\n' '{"Items":[{"pk":{"S":"POOL#sample"},"sk":{"S":"META"}}]}'
    fi
    ;;
  "dynamodb delete-item"|"iam update-assume-role-policy")
    printf '%s %s\n' "${FAKE_AWS_LOG:-}" "$*" >>"${FAKE_LOG:?}"
    ;;
  "iam get-role")
    printf '{}\n'
    ;;
  *)
    printf 'unexpected fake aws call: %s\n' "$*" >&2
    exit 1
    ;;
esac
AWS
chmod +x "$TMP_DIR/aws"

export PATH="$TMP_DIR:$PATH"
export AWS_PROFILE=sample-profile
export AWS_REGION=ap-northeast-1
export TRIAL_EXPECTED_ACCOUNT_ID=111122223333
export TRIAL_USER_POOL_ID=sample-pool
export TRIAL_END_AT_PARAMETER=/rolust/trial/end-at
export TRIAL_BASELINE_DIR="$TMP_DIR/baseline"
export TRIAL_STATE_TABLE=sample-state
export TRIAL_CHANGE_REQUEST_TABLE=sample-change-requests
export TRIAL_ROLE_NAMES=trial-role
export FAKE_LOG="$TMP_DIR/aws.log"
export FAKE_AWS_LOG=called
mkdir -p "$TRIAL_BASELINE_DIR"
touch "$TRIAL_BASELINE_DIR/.trial-reset-ok"

if FAKE_TRIAL_END_AT=2999-12-31T00:00:00Z "$SCRIPT_DIR/create-trial-user.sh" user@example.com >/dev/null 2>&1; then
  printf 'active trial was not rejected\n' >&2
  exit 1
fi

if env -u TRIAL_USER_POOL_ID FAKE_TRIAL_END_AT=1970-01-01T00:00:00Z \
  "$SCRIPT_DIR/create-trial-user.sh" user@example.com >/dev/null 2>&1; then
  printf 'missing required environment was not rejected\n' >&2
  exit 1
fi

if FAKE_ACCOUNT_ID=999988887777 FAKE_TRIAL_END_AT=1970-01-01T00:00:00Z \
  "$SCRIPT_DIR/create-trial-user.sh" user@example.com >/dev/null 2>&1; then
  printf 'unexpected AWS account was not rejected\n' >&2
  exit 1
fi

if FAKE_TRIAL_END_AT="$(date -u -d '-1 hour' '+%Y-%m-%dT%H:%M:%SZ')" \
  "$SCRIPT_DIR/create-trial-user.sh" user@example.com >/dev/null 2>&1; then
  printf 'token grace period was not enforced\n' >&2
  exit 1
fi

if env -u TRIAL_ROLE_NAMES FAKE_TRIAL_END_AT=1970-01-01T00:00:00Z \
  "$SCRIPT_DIR/create-trial-user.sh" user@example.com >/dev/null 2>&1; then
  printf 'missing role list was not rejected\n' >&2
  exit 1
fi

FAKE_TRIAL_END_AT=1970-01-01T00:00:00Z "$SCRIPT_DIR/create-trial-user.sh" user@example.com >/dev/null
grep -q called "$FAKE_LOG"
FAKE_TRIAL_END_AT=1970-01-01T00:00:00Z "$SCRIPT_DIR/reset-trial-site.sh" >/dev/null
[[ -f "$TRIAL_BASELINE_DIR/.trial-reset-ok" ]]
grep -q 'sample-state.*ASSIGN#user#role' "$FAKE_LOG"
if grep -q 'sample-state.*META' "$FAKE_LOG"; then
  printf 'state metadata was deleted\n' >&2
  exit 1
fi
rm -f "$TRIAL_BASELINE_DIR/.trial-reset-ok"
env -u TRIAL_ROLE_NAMES FAKE_TRIAL_END_AT=1970-01-01T00:00:00Z \
  "$SCRIPT_DIR/reset-trial-site.sh" >/dev/null
[[ -f "$TRIAL_BASELINE_DIR/.trial-reset-ok" ]]

printf 'trial scripts: PASS\n'
