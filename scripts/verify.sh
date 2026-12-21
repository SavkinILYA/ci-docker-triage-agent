#!/usr/bin/env bash
set -euo pipefail

DOCKERFILE="${1:-evals/fixtures/broken-apt-cache/Dockerfile}"
TARGET_DIR="${2:-$(dirname "$DOCKERFILE")}"
ATTEMPT="${3:-1}"
MAX_RETRIES="${MAX_RETRIES:-3}"
TAG="${IMAGE_TAG:-triage-verify:local}"
FIXTURE_NAME="${4:-$(basename "$TARGET_DIR")}"
OUT_DIR="artifacts/${FIXTURE_NAME}/attempt-${ATTEMPT}"
SKIP_TRIVY="${SKIP_TRIVY:-0}"

if [ "$ATTEMPT" -gt "$MAX_RETRIES" ]; then
  echo "verify: эскалация на человека (attempt ${ATTEMPT} > MAX_RETRIES=${MAX_RETRIES})" >&2
  exit 3
fi

mkdir -p "$OUT_DIR"

run_gate() {
  local name="$1"
  local log_file="$OUT_DIR/${name}.log"
  shift

  set +e
  "$@" >"$log_file" 2>&1
  local rc=$?
  set -e

  echo "gate=${name} attempt=${ATTEMPT} rc=${rc}"
  return "$rc"
}

status=0

# 1. hadolint (валим только на error; warning остаются в логе)
if command -v hadolint >/dev/null 2>&1; then
  run_gate hadolint hadolint --failure-threshold error "$DOCKERFILE" || status=1
else
  run_gate hadolint docker run --rm -i hadolint/hadolint hadolint --failure-threshold error - < "$DOCKERFILE" || status=1
fi

# 2. docker build
run_gate docker_build docker build -f "$DOCKERFILE" -t "$TAG" . || status=1

# 3. gitleaks
if command -v gitleaks >/dev/null 2>&1; then
  run_gate gitleaks gitleaks detect --source "$TARGET_DIR" --no-git --exit-code 1 || status=1
else
  run_gate gitleaks docker run --rm -v "$PWD:/src" zricethezav/gitleaks:latest \
    detect --source "/src/${TARGET_DIR#./}" --no-git --exit-code 1 || status=1
fi

# 4. trivy (порог HIGH,CRITICAL; при SKIP_TRIVY=1 пропускаем)
if [ "$SKIP_TRIVY" = "1" ]; then
  echo "gate=trivy attempt=${ATTEMPT} rc=skipped"
else
  mkdir -p "$HOME/.cache/trivy"
  if command -v trivy >/dev/null 2>&1; then
    run_gate trivy trivy fs --cache-dir "$HOME/.cache/trivy" --scanners secret,misconfig --severity HIGH,CRITICAL --exit-code 1 "$TARGET_DIR" || status=1
  else
    run_gate trivy docker run --rm \
      -v "$PWD:/src" \
      -v "$HOME/.cache/trivy:/root/.cache/" \
      aquasec/trivy:latest fs --scanners secret,misconfig --severity HIGH,CRITICAL --exit-code 1 "/src/${TARGET_DIR#./}" || status=1
  fi
fi

printf '{"attempt":%s,"max_retries":%s,"status":"%s"}\n' \
  "$ATTEMPT" "$MAX_RETRIES" "$([ "$status" -eq 0 ] && echo PASS || echo FAIL)" \
  > "$OUT_DIR/summary.json"

exit "$status"
