#!/usr/bin/env python3
"""The public checkout may track placeholder .env.example files only."""
from pathlib import Path
import runpy

restricted = runpy.run_path(str(Path(__file__).resolve().parents[1] / "scripts/check-publication.py"))["restricted"]
assert not restricted("apps/server/.env.example")
for name in (".env", ".env.schema", ".env.local", ".env.production", ".private/report.md"):
    assert restricted("apps/server/" + name), name
print("Publication filename checks passed.")
