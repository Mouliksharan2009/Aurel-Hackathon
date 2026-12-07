"""Precise, text-aware Android control over adb.

Examples:
  python tools/adb_ui.py dump
  python tools/adb_ui.py tap "Translate"
  python tools/adb_ui.py wait "INTERPRETER" --timeout 30
  python tools/adb_ui.py type "Conversation code" --text "ABCD2345"
  python tools/adb_ui.py press back
  python tools/adb_ui.py screenshot .runlogs/screen.png

This uses the real Android accessibility tree, not guessed screen coordinates.
For smooth free-hand mouse/keyboard control, use tools/phone_control.ps1
(scrcpy) instead.
"""

from __future__ import annotations

import argparse
import os
import re
import shlex
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from dataclasses import dataclass
from pathlib import Path

BOUNDS_RE = re.compile(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]")
PACKAGE = "ai.aurel.aurel"


def find_adb() -> str:
    local = Path(os.environ.get("LOCALAPPDATA", "")) / "Android" / "Sdk" / "platform-tools" / "adb.exe"
    if local.exists():
        return str(local)
    return "adb"


ADB = find_adb()


def online_devices() -> list[str]:
    result = subprocess.run([ADB, "devices"], capture_output=True, text=True, timeout=20)
    devices: list[str] = []
    for line in result.stdout.splitlines():
        match = re.match(r"^(\S+)\s+device$", line.strip())
        if match:
            devices.append(match.group(1))
    return devices


def resolve_serial(requested: str | None) -> str:
    devices = online_devices()
    if requested:
        if requested in devices:
            return requested
        raise SystemExit(f"Device {requested} is not online. Online: {devices or 'none'}")
    physical = [item for item in devices if not item.startswith("emulator-")]
    if len(physical) == 1:
        return physical[0]
    if len(devices) == 1:
        return devices[0]
    if physical:
        return physical[0]
    raise SystemExit("No online Android device found. Check USB debugging authorization.")


def adb(serial: str, *args: str, text: bool = False, timeout: int = 40) -> str:
    result = subprocess.run(
        [ADB, "-s", serial, *args],
        capture_output=True,
        text=text,
        timeout=timeout,
    )
    if result.returncode != 0:
        error = result.stderr if text else result.stderr.decode("utf-8", "replace")
        raise RuntimeError(str(error).strip() or f"adb {' '.join(args)} failed")
    if text:
        return result.stdout
    return result.stdout.decode("utf-8", "replace")


@dataclass
class Node:
    text: str
    description: str
    resource_id: str
    klass: str
    clickable: bool
    enabled: bool
    bounds: tuple[int, int, int, int]

    @property
    def center(self) -> tuple[int, int]:
        x1, y1, x2, y2 = self.bounds
        return ((x1 + x2) // 2, (y1 + y2) // 2)

    @property
    def label(self) -> str:
        return self.text or self.description or self.resource_id


def ui_xml(serial: str) -> str:
    remote = "/sdcard/aurel_ui.xml"
    last_error = ""
    for _ in range(3):
        try:
            adb(serial, "shell", "uiautomator", "dump", remote, timeout=25)
            xml = adb(serial, "exec-out", "cat", remote, text=True, timeout=25)
            if "<hierarchy" in xml:
                return xml
            last_error = "uiautomator returned no hierarchy"
        except Exception as exc:
            last_error = str(exc)
        time.sleep(0.6)
    raise RuntimeError(f"Could not read the Android UI tree: {last_error}")


def nodes(serial: str) -> list[Node]:
    root = ET.fromstring(ui_xml(serial))
    found: list[Node] = []
    for item in root.iter("node"):
        match = BOUNDS_RE.search(item.attrib.get("bounds", ""))
        if not match:
            continue
        x1, y1, x2, y2 = (int(value) for value in match.groups())
        if x2 <= x1 or y2 <= y1:
            continue
        found.append(
            Node(
                text=item.attrib.get("text", "").strip(),
                description=item.attrib.get("content-desc", "").strip(),
                resource_id=item.attrib.get("resource-id", "").strip(),
                klass=item.attrib.get("class", "").strip(),
                clickable=item.attrib.get("clickable") == "true",
                enabled=item.attrib.get("enabled", "true") == "true",
                bounds=(x1, y1, x2, y2),
            )
        )
    return found


def matches(node: Node, target: str, exact: bool) -> bool:
    needle = target.casefold()
    values = (node.text.casefold(), node.description.casefold(), node.resource_id.casefold())
    if exact:
        return any(value == needle for value in values)
    return any(needle in value for value in values if value)


def choose(nodes_: list[Node], target: str, exact: bool) -> Node:
    candidates = [node for node in nodes_ if node.enabled and matches(node, target, exact)]
    if not candidates:
        visible = "\n".join(
            f"  {node.klass}: {node.label[:100]} {node.bounds}"
            for node in nodes_
            if node.label or node.clickable
        )
        raise SystemExit(f"No UI node matches {target!r}. Visible nodes:\n{visible}")
    # Prefer directly clickable, then editable fields, then larger targets.
    candidates.sort(
        key=lambda node: (
            0 if node.clickable else 1,
            0 if "EditText" in node.klass else 1,
            -(node.bounds[2] - node.bounds[0]) * (node.bounds[3] - node.bounds[1]),
        )
    )
    return candidates[0]


def tap(serial: str, x: int, y: int) -> None:
    adb(serial, "shell", "input", "tap", str(x), str(y))


def clear_and_type(serial: str, value: str) -> None:
    try:
        adb(serial, "shell", "input", "keyevent", "KEYCODE_MOVE_END")
        adb(serial, "shell", "input", "keycombination", "KEYCODE_CTRL_LEFT", "KEYCODE_A")
        adb(serial, "shell", "input", "keyevent", "KEYCODE_DEL")
    except Exception:
        for _ in range(80):
            adb(serial, "shell", "input", "keyevent", "KEYCODE_DEL")
    payload = value.replace(" ", "%s")
    shell_value = "'" + payload.replace("'", "'\\''") + "'"
    adb(serial, "shell", f"input text {shell_value}", timeout=60)


def resolve_key(value: str) -> str:
    if value.isdigit():
        return value
    upper = value.upper()
    aliases = {
        "ENTER": "KEYCODE_ENTER",
        "BACK": "KEYCODE_BACK",
        "HOME": "KEYCODE_HOME",
        "TAB": "KEYCODE_TAB",
        "ESC": "KEYCODE_ESCAPE",
        "DELETE": "KEYCODE_DEL",
        "SPACE": "KEYCODE_SPACE",
    }
    return aliases.get(upper, upper)


def main() -> int:
    parser = argparse.ArgumentParser(description="Text-aware adb UI automation")
    parser.add_argument("--serial", help="adb serial; defaults to the only physical device")
    sub = parser.add_subparsers(dest="command", required=True)

    sub.add_parser("devices")
    sub.add_parser("dump")

    tap_text = sub.add_parser("tap")
    tap_text.add_argument("target", nargs="?")
    tap_text.add_argument("--exact", action="store_true")
    tap_text.add_argument("--x", type=int)
    tap_text.add_argument("--y", type=int)

    wait = sub.add_parser("wait")
    wait.add_argument("target")
    wait.add_argument("--timeout", type=float, default=30)
    wait.add_argument("--exact", action="store_true")

    type_cmd = sub.add_parser("type")
    type_cmd.add_argument("field", nargs="?")
    type_cmd.add_argument("--text", required=True)
    type_cmd.add_argument("--exact", action="store_true")

    press = sub.add_parser("press")
    press.add_argument("key")

    shot = sub.add_parser("screenshot")
    shot.add_argument("path")

    app = sub.add_parser("launch")
    app.add_argument("--package", default=PACKAGE)

    args = parser.parse_args()
    if args.command == "devices":
        for device in online_devices():
            print(device)
        return 0 if online_devices() else 1

    serial = resolve_serial(args.serial)

    if args.command == "dump":
        for node in nodes(serial):
            if node.label or node.clickable or "EditText" in node.klass:
                print(f"{node.klass:40} {node.bounds} clickable={node.clickable} {node.label}")
        return 0

    if args.command == "tap":
        if args.x is not None and args.y is not None:
            tap(serial, args.x, args.y)
            return 0
        if not args.target:
            raise SystemExit("tap needs a target or --x/--y")
        node = choose(nodes(serial), args.target, args.exact)
        tap(serial, *node.center)
        print(f"Tapped {node.label!r} at {node.center}")
        return 0

    if args.command == "wait":
        deadline = time.monotonic() + args.timeout
        while time.monotonic() < deadline:
            if any(matches(node, args.target, args.exact) for node in nodes(serial)):
                print(f"Found {args.target!r}")
                return 0
            time.sleep(0.7)
        raise SystemExit(f"Timed out waiting for {args.target!r}")

    if args.command == "type":
        if args.field:
            node = choose(nodes(serial), args.field, args.exact)
            tap(serial, *node.center)
            time.sleep(0.25)
        clear_and_type(serial, args.text)
        print("Text entered")
        return 0

    if args.command == "press":
        adb(serial, "shell", "input", "keyevent", resolve_key(args.key))
        return 0

    if args.command == "screenshot":
        data = subprocess.run(
            [ADB, "-s", serial, "exec-out", "screencap", "-p"],
            capture_output=True,
            timeout=40,
        )
        if data.returncode != 0 or not data.stdout:
            raise SystemExit("Screenshot failed")
        Path(args.path).parent.mkdir(parents=True, exist_ok=True)
        Path(args.path).write_bytes(data.stdout)
        print(args.path)
        return 0

    if args.command == "launch":
        adb(serial, "shell", "am", "force-stop", args.package)
        adb(serial, "shell", "am", "start", "-n", f"{args.package}/.MainActivity")
        print(f"Launched {args.package}")
        return 0

    return 1


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (RuntimeError, subprocess.TimeoutExpired) as exc:
        print(f"error: {exc}", file=sys.stderr)
        raise SystemExit(1)
