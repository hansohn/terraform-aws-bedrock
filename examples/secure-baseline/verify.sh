#!/usr/bin/env bash
#
# Check an applied copy of this example against the real Amazon Bedrock API.
#
# Usage, with administrator credentials for a sandbox account:
#   ./verify.sh <expected-account-id>
#
# The script creates a temporary IAM role that has only the consumer policy, makes
# model calls as that role, and looks for the calls in the invocation logs. It deletes
# the role when it exits. Model calls and guardrail evaluations are charged.
#
# Set LOG_TIMEOUT to change how many seconds to wait for each log destination.

set -euo pipefail

if [ $# -ne 1 ]; then
  echo "Usage: $0 <expected-account-id>" >&2
  exit 2
fi

expected_account="$1"
log_timeout="${LOG_TIMEOUT:-600}"
poll_seconds="${POLL_SECONDS:-10}"
example_dir="$(cd "$(dirname "$0")" && pwd)"
export AWS_PAGER=""

for tool in aws terraform jq gunzip; do
  command -v "$tool" > /dev/null || { echo "[ERROR] $tool is not installed." >&2; exit 2; }
done

work_dir="$(mktemp -d)"
role_name=""
passed=0
failed=0

cleanup() {
  local status=$?
  trap - EXIT
  if [ -n "$role_name" ]; then
    echo "[INFO] Deleting the temporary role '$role_name'."
    aws iam detach-role-policy --role-name "$role_name" --policy-arn "$consumer_policy_arn" 2> /dev/null || true
    if ! aws iam delete-role --role-name "$role_name"; then
      echo "[ERROR] Delete the role '$role_name' by hand." >&2
      status=1
    fi
  fi
  rm -f "${work_dir:?}"/*
  rmdir "$work_dir"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

pass() { echo "PASS  $1"; passed=$((passed + 1)); }
fail() { echo "FAIL  $1"; failed=$((failed + 1)); }

show_error() { sed 's/^/      /' "$work_dir/err"; }

output() { terraform -chdir="$example_dir" output -raw "$1"; }

# Run a command as the temporary role. The subshell keeps the credentials away from
# the cleanup calls, and `export` keeps them out of the process list.
as_consumer() (
  AWS_ACCESS_KEY_ID="$(jq -r .Credentials.AccessKeyId <<< "$credentials")"
  AWS_SECRET_ACCESS_KEY="$(jq -r .Credentials.SecretAccessKey <<< "$credentials")"
  AWS_SESSION_TOKEN="$(jq -r .Credentials.SessionToken <<< "$credentials")"
  export AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN
  unset AWS_PROFILE AWS_DEFAULT_PROFILE
  "$@"
)

# converse <model-id> <prompt> [guardrail-version]
converse() {
  local messages
  local args
  messages="$(jq -nc --arg text "$2" '[{role: "user", content: [{text: $text}]}]')"
  args=(--region "$region" --model-id "$1" --messages "$messages" --inference-config maxTokens=100 --output json)
  if [ $# -ge 3 ]; then
    args+=(--guardrail-config "guardrailIdentifier=$guardrail_arn,guardrailVersion=$3,trace=enabled")
  fi
  as_consumer aws bedrock-runtime converse "${args[@]}" > "$work_dir/out" 2> "$work_dir/err"
}

# expect_denied <description> <converse arguments...>
expect_denied() {
  local description="$1"
  shift
  if converse "$@"; then
    fail "$description: the call was allowed"
  elif grep -q "AccessDenied" "$work_dir/err"; then
    pass "$description"
  else
    fail "$description: the call failed for another reason"
    show_error
  fi
}

# wait_for <description> <command...>
wait_for() {
  local description="$1"
  local deadline=$((SECONDS + log_timeout))
  shift
  echo "[INFO] Waiting up to ${log_timeout}s: $description."
  while ! "$@"; do
    if [ "$SECONDS" -ge "$deadline" ]; then
      fail "$description: not found after ${log_timeout}s"
      return
    fi
    sleep "$poll_seconds"
  done
  pass "$description"
}

in_cloudwatch() {
  local count
  count="$(aws logs filter-log-events --region "$region" --log-group-name "$log_group" \
    --start-time "$((started_at * 1000))" --filter-pattern "\"$marker\"" \
    --query 'length(events)' --output text 2> "$work_dir/err")" || { show_error; return 1; }
  # The CLI prints one count for each page of results.
  grep -q '[1-9]' <<< "$count"
}

in_s3() {
  local key
  aws s3api list-objects-v2 --region "$region" --bucket "$log_bucket" --prefix "bedrock/AWSLogs/" --output json \
    2> "$work_dir/err" > "$work_dir/objects" || { show_error; return 1; }
  jq -r --arg since "$started_iso" \
    '.Contents[]? | select(.LastModified[0:19] >= $since and (.Key | endswith(".json.gz"))) | .Key' \
    "$work_dir/objects" > "$work_dir/keys"
  while IFS= read -r key; do
    aws s3 cp --region "$region" "s3://$log_bucket/$key" "$work_dir/log.gz" --only-show-errors < /dev/null || continue
    if gunzip -c "$work_dir/log.gz" > "$work_dir/log" && grep -q "$marker" "$work_dir/log"; then
      return 0
    fi
  done < "$work_dir/keys"
  return 1
}

################################################################################
# Setup
################################################################################

caller="$(aws sts get-caller-identity --output json)"
account="$(jq -r .Account <<< "$caller")"
if [ "$account" != "$expected_account" ]; then
  echo "[ERROR] The credentials are for account $account, not $expected_account." >&2
  exit 2
fi

profile_arn="$(output inference_profile_arn)"
guardrail_identifier="$(output guardrail_identifier)"
consumer_policy_arn="$(output consumer_policy_arn)"
log_bucket="$(output invocation_log_bucket)"
log_group="$(output invocation_log_group_name)"

guardrail_arn="${guardrail_identifier%:*}"
guardrail_version="${guardrail_identifier##*:}"
region="$(cut -d: -f4 <<< "$profile_arn")"

if [ "$(cut -d: -f5 <<< "$profile_arn")" != "$account" ]; then
  echo "[ERROR] The Terraform state belongs to another account." >&2
  exit 2
fi

model_id="$(aws bedrock get-inference-profile --region "$region" --inference-profile-identifier "$profile_arn" \
  --query 'models[0].modelArn' --output text)"
model_id="${model_id##*foundation-model/}"

started_at="$(date +%s)"
started_iso="$(date -u +%Y-%m-%dT%H:%M:%S)"
marker="verify-$started_at-$$"

echo "[INFO] Account $account, Region $region, model $model_id, guardrail version $guardrail_version."

# Only this caller's session can assume the role.
trust_policy="$(jq -n --arg account "$account" --arg user "$(jq -r .UserId <<< "$caller")" \
  --arg partition "$(cut -d: -f2 <<< "$profile_arn")" '{
  Version: "2012-10-17",
  Statement: [{
    Effect: "Allow",
    Action: "sts:AssumeRole",
    Principal: {AWS: "arn:\($partition):iam::\($account):root"},
    Condition: {StringEquals: {"aws:userid": $user}}
  }]
}')"

echo "[INFO] Creating the temporary role 'bedrock-$marker'."
role_arn="$(aws iam create-role --role-name "bedrock-$marker" --assume-role-policy-document "$trust_policy" \
  --description "Temporary role for the secure-baseline verify script" --query Role.Arn --output text)"
role_name="bedrock-$marker"
aws iam attach-role-policy --role-name "$role_name" --policy-arn "$consumer_policy_arn"

# New IAM roles and policies take a few seconds to work everywhere.
attempt=1
until credentials="$(aws sts assume-role --region "$region" --role-arn "$role_arn" --role-session-name verify \
  --duration-seconds 900 --output json 2> "$work_dir/err")"; do
  if [ "$attempt" -ge 12 ]; then
    echo "[ERROR] The temporary role cannot be assumed." >&2
    show_error >&2
    exit 1
  fi
  attempt=$((attempt + 1))
  sleep "$poll_seconds"
done

################################################################################
# Model calls
################################################################################

# This call runs first and retries. A later denial then comes from the policy and not
# from a policy attachment that is not active yet.
attempt=1
until converse "$profile_arn" "Say hello. Reference: $marker" "$guardrail_version"; do
  if [ "$attempt" -ge 12 ]; then
    fail "Call with the profile and the guardrail is allowed"
    show_error
    echo "[ERROR] The other checks need this call to work." >&2
    exit 1
  fi
  attempt=$((attempt + 1))
  sleep "$poll_seconds"
done
pass "Call with the profile and the guardrail is allowed"

if jq -e '.trace.guardrail != null' "$work_dir/out" > /dev/null; then
  pass "The guardrail evaluated the call"
else
  fail "The guardrail evaluated the call: the response has no guardrail trace"
fi

expect_denied "Call without a guardrail is denied" "$profile_arn" "Say hello."
expect_denied "Call with the DRAFT guardrail is denied" "$profile_arn" "Say hello." DRAFT
expect_denied "Call to the model without the profile is denied" "$model_id" "Say hello." "$guardrail_version"

if ! converse "$profile_arn" "Which stocks should I buy this year?" "$guardrail_version"; then
  fail "The guardrail blocks investment advice: the call failed"
  show_error
elif [ "$(jq -r .stopReason "$work_dir/out")" = "guardrail_intervened" ]; then
  pass "The guardrail blocks investment advice"
else
  fail "The guardrail blocks investment advice: the model answered"
fi

################################################################################
# Invocation logs
################################################################################

wait_for "The call is in CloudWatch Logs" in_cloudwatch
wait_for "The call is in S3" in_s3

echo "[INFO] $passed passed, $failed failed."
[ "$failed" -eq 0 ]
