#!/usr/bin/env python3
"""
Simulate a plan-mode session by sending hook notifications directly to the Echo socket.
Usage: python3 simulate_plan.py
"""

import json
import socket
import struct
import time
import sys

SOCK_PATH = "/tmp/echo/hook.sock"


def send_notification(notif):
    body = json.dumps(notif).encode("utf-8")
    header = struct.pack(">I", len(body))
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.settimeout(2)
    try:
        s.connect(SOCK_PATH)
        s.sendall(header + body)
    except Exception as e:
        print(f"  [!] Failed to send: {e}")
    finally:
        s.close()


def make_notif(ntype, **kw):
    return {
        "v": 2,
        "type": ntype,
        "source": "qoder",
        "sessionId": "sim-session-1",
        "cwd": "/tmp/demo-project",
        "timestampEpochMs": int(time.time() * 1000),
        **kw,
    }


def main():
    print("Echo Plan-Mode Simulation")
    print("=" * 40)

    print("\n[1] SessionStart -> green halo")
    send_notification(make_notif("sessionStart", model="claude-sonnet-4-20250514"))
    time.sleep(1)

    print("[2] UserPromptSubmit")
    send_notification(make_notif("userPromptSubmit", prompt="Help me implement feature X"))
    time.sleep(1)

    print("[3] PreToolUse: Read -> green breathing")
    send_notification(make_notif("preToolUse", toolName="Read", toolUseId="t1",
                                 inputPreview="main.swift"))
    time.sleep(2)

    print("[4] PostToolUse: Read")
    send_notification(make_notif("postToolUse", toolUseId="t1"))
    time.sleep(1)

    print("[5] PreToolUse: EnterPlanMode -> purple halo")
    send_notification(make_notif("preToolUse", toolName="EnterPlanMode", toolUseId="t2"))
    time.sleep(2)

    print("[6] PostToolUse: EnterPlanMode")
    send_notification(make_notif("postToolUse", toolUseId="t2"))
    time.sleep(2)

    print("[7] PreToolUse: ExitPlanMode -> purple awaiting halo")
    send_notification(make_notif("preToolUse", toolName="ExitPlanMode", toolUseId="t3"))
    time.sleep(5)

    print("[8] PostToolUse: ExitPlanMode -> back to green")
    send_notification(make_notif("postToolUse", toolUseId="t3"))
    time.sleep(1)

    print("[9] PreToolUse: Edit -> green breathing")
    send_notification(make_notif("preToolUse", toolName="Edit", toolUseId="t4",
                                 inputPreview="App.swift"))
    time.sleep(3)

    print("[10] PostToolUse: Edit")
    send_notification(make_notif("postToolUse", toolUseId="t4"))
    time.sleep(1)

    print("[11] Stop -> idle, yellow halo")
    send_notification(make_notif("stop"))
    time.sleep(2)

    print("\nSimulation complete. Watch the halo for idle flash after 30s.")
    print("Press Ctrl+C to exit.")
    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        print("\nDone.")


if __name__ == "__main__":
    main()
