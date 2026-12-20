#!/usr/bin/env bash
set -euo pipefail

BASE_REF="${1:-HEAD}"
PROTECTED_REGEX='^(tests/|policies/|\.github/workflows/|scripts/diff-guard\.sh$|scripts/verify\.sh$)'

if ! git rev-parse --verify --quiet "$BASE_REF" >/dev/null && [ "$BASE_REF" != "--staged" ]; then
  echo "ERROR: invalid base ref: $BASE_REF" >&2
  exit 2
fi

if [ "$BASE_REF" = "--staged" ]; then
  CHANGED_FILES="$(git diff --cached --name-only --diff-filter=ACMRD)"
else
  CHANGED_FILES="$(git diff --name-only --diff-filter=ACMRD "$BASE_REF"...HEAD 2>/dev/null || git diff --name-only --diff-filter=ACMRD "$BASE_REF")"
fi

if [ -z "$CHANGED_FILES" ]; then
  echo "diff-guard: no changed files"
  exit 0
fi

VIOLATIONS="$(printf '%s\n' "$CHANGED_FILES" | grep -E "$PROTECTED_REGEX" || true)"

if [ -n "$VIOLATIONS" ]; then
  echo "diff-guard: BLOCKED modification of protected paths:" >&2
  printf '%s\n' "$VIOLATIONS" | sed 's/^/  - /' >&2
  exit 1
fi

echo "diff-guard: OK"
