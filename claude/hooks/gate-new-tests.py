#!/usr/bin/env python3
"""PreToolUse/Edit|Write|MultiEdit hook: make Claude justify each new test function.

The first attempt to add a given `def test_…` to a test file is denied with a
prompt to look for an existing test to extend. Retrying the same test name in
the same session is allowed, so a justified new test costs one round-trip.
"""

import json
import re
import sys
import tempfile
from pathlib import Path

TEST_DEF = re.compile(r"^\s*(?:async\s+)?def\s+(test_\w+)", re.MULTILINE)


def is_test_file(path: Path) -> bool:
    return path.suffix == ".py" and (
        path.name.startswith("test_")
        or path.stem.endswith("_test")
        or any(p in {"tests", "test"} for p in path.parts)
    )


def names(text: str) -> set[str]:
    return set(TEST_DEF.findall(text or ""))


def main() -> None:
    data = json.load(sys.stdin)
    inp = data.get("tool_input", {})
    path = Path(inp.get("file_path", ""))
    if not is_test_file(path):
        return

    match data.get("tool_name"):
        case "Write":
            old = path.read_text() if path.is_file() else ""
            added = names(inp.get("content", "")) - names(old)
        case "Edit":
            added = names(inp.get("new_string", "")) - names(inp.get("old_string", ""))
        case "MultiEdit":
            edits = inp.get("edits", [])
            added = set().union(*(names(e.get("new_string", "")) for e in edits)) - set().union(
                *(names(e.get("old_string", "")) for e in edits)
            )
        case _:
            return
    if not added:
        return

    # remember which (file, test) pairs were already challenged this session
    state_dir = Path(tempfile.gettempdir()) / "claude-test-gate"
    state_dir.mkdir(exist_ok=True)
    state_file = state_dir / f"{data.get('session_id', 'unknown')}.json"
    try:
        seen = set(json.loads(state_file.read_text()))
    except (OSError, ValueError):
        seen = set()
    keys = {f"{path}::{n}" for n in added}
    if keys <= seen:
        return  # retry after justification
    state_file.write_text(json.dumps(sorted(seen | keys)))

    reason = (
        f"New test function(s) {', '.join(sorted(added))} in {path.name}. "
        "Per CLAUDE.md, a new test is the last resort: grep the test dir for an existing test "
        "to extend, merge with, or parametrize (including parametrized error tables). "
        "If one fits, do that instead. If none does, name in your reply the existing test(s) "
        "you considered and why they don't fit, then retry this exact edit (it will pass)."
    )
    json.dump(
        {
            "hookSpecificOutput": {
                "hookEventName": "PreToolUse",
                "permissionDecision": "deny",
                "permissionDecisionReason": reason,
            }
        },
        sys.stdout,
    )


if __name__ == "__main__":
    main()
