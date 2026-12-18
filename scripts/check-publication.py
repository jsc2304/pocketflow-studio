#!/usr/bin/env python3
"""Check staged or historical paths and scan their contents without printing secrets."""

import argparse
from pathlib import Path, PurePosixPath
import os
import subprocess
import sys


def restricted(path):
    parts = PurePosixPath(path.lower()).parts
    name = parts[-1]
    return (
        ".private" in parts
        or name in {"credentials.json", "auth.json", "id_ed25519", "id_rsa"}
        or ((name == ".env" or name.startswith(".env.")) and name != ".env.example")
        or name.endswith((".keychain-db", ".p12", ".pfx", ".mobileprovision"))
    )


# Varlock declarations already public in the original upstream history. Pin the
# introducing commits and blobs. Current files and later reintroductions still fail.
_initial = "4fdf1ff90b89afcebc4ab0708d39f7c2f935d0f4"
REVIEWED_DECLARATIONS = {
    (_initial, "betterwispr-frontend/apps/server/.env.schema", "d7ddf1a3f8f6e13dd0a52f542b9f85f1d2fbd0e0"),
    (_initial, "betterwispr-frontend/apps/web/.env.schema", "f45e3a079405f3f99893ee9a65ab6d0552e62752"),
    (_initial, "betterwispr-frontend/packages/infra/.env.schema", "608eba3a921526cec71db878d8ed21e156439e91"),
    ("09a1093c62f5cd837d3606091901227fc96eb515", "betterwispr-frontend/apps/web/.env.schema",
     "5af86f806bb2f1e67366d1c583b65b5e4f3bf42d"),
}


def historical_findings(raw):
    records = iter(raw.split(b"\0"))
    commit = None
    for record in records:
        record = record.strip()
        if not record:
            continue
        if not record.startswith(b":"):
            commit = record.decode("ascii")
            continue
        path = os.fsdecode(next(records))
        blob = record.split()[3].decode("ascii")
        if restricted(path) and (commit, path, blob) not in REVIEWED_DECLARATIONS:
            yield path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("scope", choices=("staged", "history"))
    scope = parser.parse_args().scope
    root = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())
    if scope == "staged":
        paths = ["diff", "--cached", "--diff-filter=ACMRT", "--name-only", "-z"]
        scan = ["--pre-commit", "--staged"]
    else:
        paths = ["ls-tree", "-r", "--name-only", "-z", "HEAD"]
        scan = ["--log-opts=--all"]
    names = subprocess.check_output(["git", *paths], cwd=root).split(b"\0")
    blocked = {os.fsdecode(n) for n in names if n and restricted(os.fsdecode(n))}
    if scope == "history":
        raw = subprocess.check_output([
            "git", "log", "--all", "--full-history", "-m", "--no-renames", "--raw",
            "--format=%x00%H", "-z", "--no-abbrev", "--diff-filter=AMT",
        ], cwd=root)
        blocked.update(historical_findings(raw))
    if blocked:
        print(f"Found {len(blocked)} restricted path(s). Review the {scope} filenames locally.", file=sys.stderr)
    try:
        content_status = subprocess.run(["gitleaks", "git", "--redact=100", "--no-banner", *scan], cwd=root).returncode
        return content_status or int(bool(blocked))
    except FileNotFoundError:
        print("Install gitleaks to complete the publication check.", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
