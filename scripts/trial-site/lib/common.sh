#!/usr/bin/env bash
set -euo pipefail

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

trial_reset_marker() {
  printf '%s/.trial-reset-ok\n' "$TRIAL_BASELINE_DIR"
}

assert_reset_complete() {
  [[ -f "$(trial_reset_marker)" ]] ||
    die "trial reset has not completed successfully"
}

acquire_trial_lock() {
  local lock_dir="$TRIAL_BASELINE_DIR/.trial-operation.lock"
  mkdir -p "$TRIAL_BASELINE_DIR"
  if ! mkdir "$lock_dir" 2>/dev/null; then
    die "another trial operation is already running"
  fi
  trap "rmdir \"$lock_dir\" 2>/dev/null || true" EXIT
}

require_env() {
  local name=$1
  [[ -n "${!name:-}" ]] || die "$name is required"
}

aws_trial() {
  MSYS_NO_PATHCONV=1 aws "$@"
}

check_account() {
  require_env AWS_PROFILE
  require_env AWS_REGION
  require_env TRIAL_EXPECTED_ACCOUNT_ID

  [[ "$TRIAL_EXPECTED_ACCOUNT_ID" =~ ^[0-9]{12}$ ]] || die "TRIAL_EXPECTED_ACCOUNT_ID must be a 12-digit account ID"
  local actual
  actual=$(aws_trial sts get-caller-identity --query Account --output text)
  [[ "$actual" == "$TRIAL_EXPECTED_ACCOUNT_ID" ]] || die "AWS account does not match TRIAL_EXPECTED_ACCOUNT_ID"
}

read_trial_end_at() {
  require_env TRIAL_END_AT_PARAMETER
  aws_trial ssm get-parameter \
    --name "$TRIAL_END_AT_PARAMETER" \
    --query 'Parameter.Value' \
    --output text
}

epoch_for_utc() {
  local value=$1
  [[ "$value" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|\.([0-9]{3})Z)$ ]] ||
    die "trial end time must be UTC ISO 8601"
  date -u -d "$value" +%s 2>/dev/null || die "trial end time is invalid"
}

assert_trial_not_active() {
  local current
  current=$(read_trial_end_at)
  local end_epoch
  end_epoch=$(epoch_for_utc "$current")
  local now_epoch
  now_epoch=$(date -u +%s)
  (( end_epoch <= now_epoch )) || die "another trial is active"
  (( end_epoch + 86400 <= now_epoch )) || die "previous trial token grace period is still active"
}

trial_username() {
  printf 'trial-%s\n' "$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')"
}

split_roles() {
  local roles=${TRIAL_ROLE_NAMES:-}
  [[ -n "$roles" ]] || die "TRIAL_ROLE_NAMES is required"
  tr ',' ' ' <<<"$roles"
}

baseline_file_uri() {
  local path=$1
  if command -v cygpath >/dev/null 2>&1; then
    printf 'file://%s\n' "$(cygpath -m "$path")"
  else
    printf 'file://%s\n' "$path"
  fi
}
