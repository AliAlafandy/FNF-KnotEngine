#!/usr/bin/env python3
"""KnotEngine mod editing and test-play workbench.

Examples:
  python3 tools/mod_workbench.py list
  python3 tools/mod_workbench.py edit MyMod scripts/MyMod.lua
  python3 tools/mod_workbench.py new-script MyMod events --language lua
  python3 tools/mod_workbench.py test MyMod --target linux --debug
"""

from __future__ import annotations

import argparse
import os
import platform
import shlex
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[1]
DEFAULT_MODS_DIR = REPO_ROOT / "mods"
SCRIPT_EXTENSIONS = {".lua", ".hx", ".hscript", ".hxs"}

LUA_STARTER = """-- KnotEngine mod script\n\nfunction onCreate()\n    -- Initialization code.\nend\n\nfunction onUpdate(elapsed)\n    -- Keep per-frame work small.\nend\n\nfunction onBeatHit()\n    -- Beat callback.\nend\n"""

HSCRIPT_STARTER = """// KnotEngine HScript mod script\n\nfunction onCreate()\n{\n    // Initialization code.\n}\n\nfunction onUpdate(elapsed:Float)\n{\n    // Keep per-frame work small.\n}\n\nfunction onBeatHit()\n{\n    // Beat callback.\n}\n"""


def parser() -> argparse.ArgumentParser:
    root = argparse.ArgumentParser(description="KnotEngine Mod editing and test-play workbench")
    root.add_argument("--mods-dir", default=str(DEFAULT_MODS_DIR), help="Mods directory")
    commands = root.add_subparsers(dest="command", required=True)

    commands.add_parser("list", help="List available mods and scripts")

    edit = commands.add_parser("edit", help="Open a mod file in the configured editor")
    edit.add_argument("mod")
    edit.add_argument("file", nargs="?", help="Mod-relative path; defaults to pack.json")

    new_script = commands.add_parser("new-script", help="Create and open a new script")
    new_script.add_argument("mod")
    new_script.add_argument("name", help="Script name without extension")
    new_script.add_argument("--language", choices=("lua", "hscript"), default="lua")
    new_script.add_argument("--no-open", action="store_true")

    test = commands.add_parser("test", help="Build and launch the engine for test play")
    test.add_argument("mod", help="Mod to enable before launch")
    test.add_argument("--target", help="Lime target (default: host platform)")
    test.add_argument("--debug", action="store_true", help="Use a debug build (default)")
    test.add_argument("--release", action="store_true", help="Use a release build")
    test.add_argument("--extra", nargs=argparse.REMAINDER, help="Extra arguments after --")

    return root


def mods_root(args: argparse.Namespace) -> Path:
    return Path(args.mods_dir).expanduser().resolve()


def safe_mod_path(root: Path, mod: str) -> Path:
    if not mod or Path(mod).name != mod or mod in {".", ".."}:
        raise ValueError("invalid mod name")
    path = root / mod
    if not path.is_dir():
        raise FileNotFoundError(f"mod not found: {path}")
    return path


def safe_relative_path(root: Path, relative: str) -> Path:
    path = (root / relative).resolve()
    if path != root and root not in path.parents:
        raise ValueError("file path must stay inside the mod directory")
    return path


def editor_command(path: Path) -> list[str]:
    configured = os.environ.get("KNOT_EDITOR") or os.environ.get("VISUAL") or os.environ.get("EDITOR")
    if configured:
        return shlex.split(configured) + [str(path)]
    system = platform.system()
    if system == "Windows":
        return ["notepad", str(path)]
    if system == "Darwin":
        return ["open", str(path)]
    for command in ("xdg-open", "nano", "vi"):
        if shutil.which(command):
            return [command, str(path)]
    raise RuntimeError("no editor found; set KNOT_EDITOR, VISUAL, or EDITOR")


def open_editor(path: Path) -> int:
    print("Opening:", path)
    return subprocess.call(editor_command(path), cwd=REPO_ROOT)


def list_mods(root: Path) -> int:
    if not root.exists():
        print(f"No mods directory yet: {root}")
        return 0
    mods = sorted(path for path in root.iterdir() if path.is_dir())
    if not mods:
        print("No mods found.")
        return 0
    for mod in mods:
        scripts = sorted(path.relative_to(mod).as_posix() for path in mod.rglob("*") if path.is_file() and path.suffix.lower() in SCRIPT_EXTENSIONS)
        print(f"{mod.name}/")
        print(f"  pack.json: {'yes' if (mod / 'pack.json').exists() else 'no'}")
        for script in scripts:
            print(f"  script: {script}")
    return 0


def command_edit(args: argparse.Namespace) -> int:
    mod = safe_mod_path(mods_root(args), args.mod)
    relative = args.file or "pack.json"
    path = safe_relative_path(mod, relative)
    if not path.exists():
        raise FileNotFoundError(f"file not found: {path}")
    return open_editor(path)


def command_new_script(args: argparse.Namespace) -> int:
    mod = safe_mod_path(mods_root(args), args.mod)
    extension = ".lua" if args.language == "lua" else ".hx"
    name = Path(args.name).name
    if name != args.name or not name:
        raise ValueError("script name must be a single filename")
    path = safe_relative_path(mod, f"scripts/{name}{extension}")
    if path.exists():
        raise FileExistsError(f"script already exists: {path}")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(LUA_STARTER if args.language == "lua" else HSCRIPT_STARTER, encoding="utf-8")
    print("Created:", path)
    return 0 if args.no_open else open_editor(path)


def host_target() -> str:
    system = platform.system().lower()
    return "windows" if system == "windows" else "mac" if system == "darwin" else "linux"


def enable_mod(mods_dir: Path, mod: str) -> None:
    # Mods.updateModList() will discover new folders, but writing this line makes
    # the test intent explicit and avoids relying on a previous menu visit.
    list_path = REPO_ROOT / "modsList.txt"
    existing = list_path.read_text(encoding="utf-8").splitlines() if list_path.exists() else []
    entries = {}
    for line in existing:
        parts = line.split("|", 1)
        if parts and parts[0].strip():
            entries[parts[0].strip()] = parts[1].strip() if len(parts) > 1 else "1"
    entries[mod] = "1"
    list_path.write_text("\n".join(f"{name}|{enabled}" for name, enabled in entries.items()) + "\n", encoding="utf-8")


def command_test(args: argparse.Namespace) -> int:
    root = mods_root(args)
    safe_mod_path(root, args.mod)
    if args.debug and args.release:
        raise ValueError("--debug and --release cannot be used together")
    enable_mod(root, args.mod)
    target = args.target or host_target()
    build_mode = "-release" if args.release else "-debug"
    command = ["lime", "test", target, build_mode]
    if args.extra:
        command.extend(args.extra)
    print("Launching test play:", " ".join(shlex.quote(part) for part in command))
    return subprocess.call(command, cwd=REPO_ROOT)


def main() -> int:
    args = parser().parse_args()
    try:
        if args.command == "list":
            return list_mods(mods_root(args))
        if args.command == "edit":
            return command_edit(args)
        if args.command == "new-script":
            return command_new_script(args)
        if args.command == "test":
            return command_test(args)
        raise RuntimeError("unknown command")
    except (FileNotFoundError, FileExistsError, ValueError, RuntimeError, OSError) as error:
        print(f"mod_workbench: error: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
