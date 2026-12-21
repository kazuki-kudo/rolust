#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

[[ $# -le 1 ]] || die "usage: create-trial-user.sh [email]"
require_env TRIAL_USER_POOL_ID
require_env TRIAL_END_AT_PARAMETER
require_env TRIAL_EXPECTED_ACCOUNT_ID
require_env TRIAL_BASELINE_DIR
require_env TRIAL_STATE_TABLE
require_env TRIAL_CHANGE_REQUEST_TABLE
require_env TRIAL_ROLE_NAMES
check_account
assert_reset_complete
acquire_trial_lock
assert_trial_not_active

if [[ $# -eq 1 ]]; then
  email=$1
else
  read -r -p "Applicant email (not logged): " email
fi
[[ "$email" == *@*.* ]] || die "email is invalid"
mkdir -p "$TRIAL_BASELINE_DIR"

for role_name in $(split_roles); do
  baseline_file="$TRIAL_BASELINE_DIR/$role_name.json"
  if [[ ! -e "$baseline_file" ]]; then
    aws_trial iam get-role \
      --role-name "$role_name" \
      --query 'Role.AssumeRolePolicyDocument' \
      --output json >"$baseline_file"
  fi
done

username=$(trial_username)
end_at=$(date -u -d '+3 days' '+%Y-%m-%dT%H:%M:%SZ')

if ! aws_trial cognito-idp admin-create-user \
  --user-pool-id "$TRIAL_USER_POOL_ID" \
  --username "$username" \
  --user-attributes "Name=email,Value=$email" \
  --desired-delivery-mediums EMAIL \
  >/dev/null; then
  die "Cognito user creation failed"
fi

if ! aws_trial cognito-idp admin-add-user-to-group \
  --user-pool-id "$TRIAL_USER_POOL_ID" \
  --username "$username" \
  --group-name applier \
  >/dev/null; then
  aws_trial cognito-idp admin-delete-user \
    --user-pool-id "$TRIAL_USER_POOL_ID" \
    --username "$username" \
    >/dev/null 2>&1 || true
  die "Cognito permission assignment failed; user was rolled back"
fi

if ! aws_trial ssm put-parameter \
  --name "$TRIAL_END_AT_PARAMETER" \
  --type String \
  --value "$end_at" \
  --overwrite \
  >/dev/null; then
  aws_trial cognito-idp admin-delete-user \
    --user-pool-id "$TRIAL_USER_POOL_ID" \
    --username "$username" \
    >/dev/null 2>&1 || true
  die "trial end time update failed; Cognito user was rolled back"
fi

rm -f "$(trial_reset_marker)"

printf 'trial_user=%s\n' "$username"
printf 'trial_end_at=%s\n' "$end_at"
