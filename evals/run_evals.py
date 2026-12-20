#!/usr/bin/env python3
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

FIXTURES_DIR = Path("evals/fixtures")
VERIFY_SCRIPT = Path("scripts/verify.sh")

FIXTURE_SPECS: list[tuple[str, str]] = [
    ("broken-apt-cache", "FAIL"),
    ("leaked-arg-secret", "FAIL"),
    ("runs-as-root", "FAIL"),
    ("broken-copy-path", "FAIL"),
    ("unpinned-base-tag", "FAIL"),
    ("multi-stage-leak", "FAIL"),
]


def main() -> int:
    if not VERIFY_SCRIPT.exists():
        print("ERROR: scripts/verify.sh not found", file=sys.stderr)
        return 2

    skip_trivy = os.environ.get("SKIP_TRIVY", "0")
    expected_override = os.environ.get("EXPECTED_STATUS")

    rows: list[tuple[str, str, str, str, int]] = []
    eval_passed = 0

    for name, default_expected in FIXTURE_SPECS:
        expected = expected_override or default_expected
        fixture_dir = FIXTURES_DIR / name
        dockerfile = fixture_dir / "Dockerfile"
        if not dockerfile.exists():
            rows.append((name, expected, "MISSING", "NO", 2))
            continue

        env = os.environ.copy()
        env["SKIP_TRIVY"] = skip_trivy
        env["IMAGE_TAG"] = f"triage-eval-{name}:local"

        proc = subprocess.run(
            [str(VERIFY_SCRIPT), str(dockerfile), str(fixture_dir), "1"],
            env=env,
            text=True,
            capture_output=True,
            check=False,
        )
        actual = "PASS" if proc.returncode == 0 else "FAIL"
        matched = actual == expected
        if matched:
            eval_passed += 1
        rows.append((name, expected, actual, "YES" if matched else "NO", proc.returncode))

    total = len(rows)
    pass_rate = (eval_passed / total * 100.0) if total else 0.0

    print(f"{'FIXTURE':<22} {'EXP':<6} {'ACT':<7} {'EVAL':<5} {'RC':<3}")
    print("-" * 49)
    for name, expected, actual, eval_ok, rc in rows:
        print(f"{name:<22} {expected:<6} {actual:<7} {eval_ok:<5} {rc:<3}")

    print("-" * 49)
    print(f"eval_pass: {eval_passed}/{total} ({pass_rate:.1f}%)  SKIP_TRIVY={skip_trivy}")

    return 0 if eval_passed == total else 1


if __name__ == "__main__":
    raise SystemExit(main())
