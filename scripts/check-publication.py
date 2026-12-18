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


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("scope", choices=("staged", "history"))
    scope = parser.parse_args().scope
    root = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())
    if scope == "staged":
        paths = ["diff", "--cached", "--diff-filter=ACMRT", "--name-only", "-z"]
        scan = ["--pre-commit", "--staged"]
    else:
        paths = ["log", "--all", "--full-history", "--format=", "--name-only", "-z"]
        scan = ["--log-opts=--all"]
    names = subprocess.check_output(["git", *paths], cwd=root).split(b"\0")
    blocked = {os.fsdecode(n) for n in names if n and restricted(os.fsdecode(n))}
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
