#!/usr/bin/env python3

import json
import shutil
import subprocess
import sys
import tempfile
import time
import uuid
from datetime import datetime, timezone
from pathlib import Path

APP = Path(sys.argv[1] if len(sys.argv) > 1 else ".build/debug/PocketFlow Studio.app")
BINARY = APP / "Contents/MacOS/PocketFlowStudio" if APP.is_dir() else APP
MEETING_ID = str(uuid.uuid4()).upper()
REFERENCE = datetime(2001, 1, 1, tzinfo=timezone.utc)


def seconds(year, month, day, hour):
    return (datetime(year, month, day, hour, tzinfo=timezone.utc) - REFERENCE).total_seconds()


def segment(speaker, start, text, participant=None):
    line = {"id": str(uuid.uuid4()).upper(), "speaker": speaker, "start": start, "duration": 3, "text": text, "rawText": text}
    return line | ({"participant": participant} if participant else {})


def request(id, method, params=None):
    return {"jsonrpc": "2.0", "id": id, "method": method} | ({"params": params} if params is not None else {})


def call(id, tool, arguments):
    return request(id, "tools/call", {"name": tool, "arguments": arguments})


def exchange(home, messages):
    tmp = home / "tmp"
    tmp.mkdir(exist_ok=True)
    started = time.monotonic()
    run = subprocess.run([BINARY, "--mcp"], input="".join(json.dumps(m) + "\n" for m in messages), capture_output=True, text=True,
                         timeout=30, env={"HOME": str(home), "CFFIXED_USER_HOME": str(home), "TMPDIR": str(tmp), "PATH": "/usr/bin:/bin"})
    elapsed = time.monotonic() - started
    assert run.returncode == 0, f"MCP exited with status {run.returncode}"
    for marker in (MEETING_ID, "launch budget", "Debra", "Synthetic launch sync"):
        assert marker.casefold() not in run.stderr.casefold(), "Meeting content reached stderr"
    replies = [json.loads(line) for line in run.stdout.splitlines()]
    print(f"{len(messages)} messages, {len(replies)} replies in {elapsed:.3f}s\n")
    return {r["id"]: r for r in replies}


def text(reply):
    return reply["result"]["content"][0]["text"], reply["result"]["isError"]


with tempfile.TemporaryDirectory() as root:
    home = Path(root)
    support = home / "Library/Application Support/PocketFlow Studio"
    meetings = support / "Meetings"
    meetings.mkdir(parents=True)
    meeting = {
        "id": MEETING_ID, "title": "Synthetic launch sync", "createdAt": seconds(2026, 10, 14, 9), "duration": 1930,
        "notes": "Bring the launch deck", "modelName": "smoke", "language": "en", "attendees": ["Debra Lee"], "participantNames": {"1": "Debra"},
        "summary": {"overview": "Launch moves to May.", "keyPoints": ["Beta feedback is positive"], "decisions": ["Ship in May"],
                    "actionItems": [{"id": str(uuid.uuid4()).upper(), "text": "Send recap", "isDone": False}], "generatedAt": seconds(2026, 10, 14, 10)},
        "segments": [segment("me", 12, "Morning, where are we on launch?"), segment("them", 75, "The launch budget is final", 1)],
    }
    (meetings / f"{MEETING_ID}.json").write_text(json.dumps({"version": 1, "meeting": meeting}))
    (meetings / "broken.json").write_text("not json")
    before = {p.name: p.read_bytes() for p in meetings.iterdir()}
    handshake = [
        request(1, "initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "smoke", "version": "1"}}),
        {"jsonrpc": "2.0", "method": "notifications/initialized"},
        request(2, "tools/list"),
    ]

    print("Connected apps off (no workspace.json)")
    off = exchange(home, handshake + [call(3, "list_meetings", {})])
    assert off[1]["result"]["protocolVersion"] == "2025-06-18"
    assert {t["name"] for t in off[2]["result"]["tools"]} == {"list_meetings", "get_meeting", "search_meetings"}
    assert text(off[3]) == ("Connected apps is off. Turn it on in PocketFlow Studio Settings > Connected apps, then try again.", True)

    settings = {"selectedModelID": "apple", "language": "auto", "autoPaste": True, "saveHistory": True, "showCapsule": True,
                "launchAtLogin": False, "silenceThreshold": 0.002, "mcpServer": True}
    (support / "workspace.json").write_text(json.dumps({"version": 1, "settings": settings, "history": [], "vocabulary": []}))
    print("Connected apps on")
    on = exchange(home, handshake + [
        call(3, "list_meetings", {}),
        call(4, "get_meeting", {"id": MEETING_ID}),
        call(5, "search_meetings", {"query": "LAUNCH BUDGET"}),
        request(6, "resources/list"),
        call(7, "list_meetings", {"offset": None}),
        call(8, "search_meetings", {"query": "launch", "from": None}),
        call(9, "list_meetings", {"to": None}),
    ])
    listed, failed = text(on[3])
    assert not failed and listed.startswith("Meetings 1-1 of 1") and "Skipped 1 meeting file" in listed, listed
    got, failed = text(on[4])
    assert not failed and "[01:15] Debra: The launch budget is final" in got and "- [ ] Send recap" in got, got
    found, failed = text(on[5])
    assert not failed and found.startswith("Matches 1-1 of 1"), found
    assert on[6]["error"]["code"] == -32601
    for response_id, field in ((7, "offset"), (8, "from"), (9, "to")):
        message, failed = text(on[response_id])
        assert failed and message.startswith(f"{field} must be"), field
    assert before == {p.name: p.read_bytes() for p in meetings.iterdir()}, "meeting files changed"
    with tempfile.TemporaryDirectory() as restored_root:
        restored_home = Path(restored_root)
        restored_support = restored_home / support.relative_to(home)
        restored_support.mkdir(parents=True)
        shutil.copy2(support / "workspace.json", restored_support)
        lookup = call(4, "get_meeting", {"id": MEETING_ID})
        missing, failed = text(exchange(restored_home, [lookup])[4])
        assert failed and missing.startswith(f"No saved meeting has id {MEETING_ID}."), missing

        restored_meetings = restored_support / "Meetings"
        shutil.copytree(meetings, restored_meetings, dirs_exist_ok=True)
        assert text(exchange(restored_home, [lookup])[4]) == (got, False)
        assert before == {p.name: p.read_bytes() for p in restored_meetings.iterdir()}
    print("PASS")
