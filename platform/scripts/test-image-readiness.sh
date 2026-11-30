#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -f "$tmp/aws" "$tmp/values" "$tmp/log"; rmdir "$tmp"' EXIT

cat > "$tmp/aws" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$1 $2" == "ecr describe-images" ]]; then
  if [[ "$MOCK_RESULT" == "error" ]]; then
    echo "simulated ECR error" >&2
    exit 1
  fi
  echo "$MOCK_RESULT"
elif [[ "$1 $2" == "cloudwatch put-metric-data" ]]; then
  printf '%s\n' "$*" >> "$MOCK_LOG"
  if [[ "${MOCK_PUBLISH_FAIL:-false}" == "true" ]]; then
    echo "simulated metric publishing error" >&2
    exit 1
  fi
else
  echo "Unexpected AWS command" >&2
  exit 1
fi
EOF
chmod +x "$tmp/aws"
export PATH="$tmp:$PATH" REPOSITORY="example" RECOVERY_REGION="us-west-2" MOCK_LOG="$tmp/log"
digest="sha256:$(printf 'a%.0s' {1..64})"
printf 'image:\n  digest: "%s"\n' "$digest" > "$tmp/values"

export MOCK_RESULT="$digest"
bash "$script_dir/check-image-readiness.sh" "$tmp/values"
grep -q -- '--value 1' "$tmp/log"

: > "$tmp/log"
export MOCK_RESULT="error"
if bash "$script_dir/check-image-readiness.sh" "$tmp/values"; then
  echo "ECR error incorrectly passed" >&2
  exit 1
fi
grep -q -- '--value 0' "$tmp/log"

: > "$tmp/log"
export MOCK_RESULT="$digest" MOCK_PUBLISH_FAIL=true
if bash "$script_dir/check-image-readiness.sh" "$tmp/values"; then
  echo "Metric publishing error incorrectly passed" >&2
  exit 1
fi
unset MOCK_PUBLISH_FAIL
grep -q -- '--value 1' "$tmp/log"

: > "$tmp/log"
export MOCK_RESULT="sha256:$(printf 'b%.0s' {1..64})"
if bash "$script_dir/check-image-readiness.sh" "$tmp/values"; then
  echo "Mismatched digest incorrectly passed" >&2
  exit 1
fi
grep -q -- '--value 0' "$tmp/log"

: > "$tmp/log"
printf 'image:\n  digest: "invalid"\n' > "$tmp/values"
if bash "$script_dir/check-image-readiness.sh" "$tmp/values"; then
  echo "Invalid digest incorrectly passed" >&2
  exit 1
fi
[[ ! -s "$tmp/log" ]] || { echo "Invalid configuration emitted a metric" >&2; exit 1; }
echo "Image readiness verifier tests passed"
