#!/usr/bin/env python3
"""The public checkout may track placeholder .env.example files only."""
from pathlib import Path
import runpy

restricted = runpy.run_path(str(Path(__file__).resolve().parents[1] / "scripts/check-publication.py"))["restricted"]
assert not restricted("apps/server/.env.example")
for name in (".env", ".env.schema", ".env.local", ".env.production", ".private/report.md"):
    assert restricted("apps/server/" + name), name
print("Publication filename checks passed.")

checks = runpy.run_path(str(Path(__file__).resolve().parents[1] / "scripts/check-publication.py"))
for commit, path, blob in checks["REVIEWED_DECLARATIONS"]:
    def raw(c, p, b):
        return f"\0{c}\0\n:000000 100644 {'0' * 40} {b} A\0{p}\0".encode()
    assert restricted(path)
    assert not list(checks["historical_findings"](raw(commit, path, blob)))
    assert list(checks["historical_findings"](raw("1" * 40, path, blob))) == [path]
    assert list(checks["historical_findings"](raw(commit, path, "1" * 40))) == [path]
    assert list(checks["historical_findings"](raw(commit, ".env", blob))) == [".env"]
