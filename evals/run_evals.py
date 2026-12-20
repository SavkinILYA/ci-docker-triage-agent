#!/usr/bin/env python3
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

FIXTURES_DIR = Path("evals/fixtures")
VERIFY_SCRIPT = Path("scripts/verify.sh")

EXPECTED_FIXTURES = [
    "broken-apt-cache",
    "leaked-arg-secret",
    "runs-as-root",
    "broken-copy-path",
    "unpinned-base-tag",
    "multi-stage-leak",
]


def main() -> int:
    if not VERIFY_SCRIPT.exists():
        print("ERROR: scripts/verify.sh not found", file=sys.stderr)
        return 2

    skip_trivy = os.environ.get("SKIP_TRIVY", "1")
    rows: list[tuple[str, str, int]] = []

    for name in EXPECTED_FIXTURES:
        fixture_dir = FIXTURES_DIR / name
        dockerfile = fixture_dir / "Dockerfile"
        if not dockerfile.exists():
            rows.append((name, "MISSING", 2))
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
        status = "PASS" if proc.returncode == 0 else "FAIL"
        rows.append((name, status, proc.returncode))

    print(f"{'FIXTURE':<24} {'STATUS':<8} {'RC':<4}")
    print("-" * 38)
    for name, status, rc in rows:
        print(f"{name:<24} {status:<8} {rc:<4}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
