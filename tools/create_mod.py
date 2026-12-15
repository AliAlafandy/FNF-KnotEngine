#!/usr/bin/env python3
"""Create a KnotEngine mod skeleton.

Examples:
  python3 tools/create_mod.py MyMod
  python3 tools/create_mod.py MyMod --script both --output mods
  python3 tools/create_mod.py MyMod --zip
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import sys
import zipfile
from pathlib import Path


MOD_NAME_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]*$")

DIRECTORIES = (
    "data",
    "fonts",
    "images",
    "music",
    "scripts",
    "shaders",
    "songs",
    "sounds",
    "stages",
    "videos",
    "weeks",
)

LUA_TEMPLATE = """-- KnotEngine mod script\n-- See docs/TemplateScript.lua for all available hooks.\n\nfunction onCreate()\n    -- Runs when the song script is created.\nend\n\nfunction onUpdate(elapsed)\n    -- Runs every frame. Keep this callback lightweight.\nend\n\nfunction onBeatHit()\n    -- Runs on every beat.\nend\n"""

HSCRIPT_TEMPLATE = """// KnotEngine HScript mod script\n// See docs/TemplateScript.hx for all available hooks.\n\nfunction onCreate()\n{\n    // Runs when the song script is created.\n}\n\nfunction onUpdate(elapsed:Float)\n{\n    // Runs every frame. Keep this callback lightweight.\n}\n\nfunction onBeatHit()\n{\n    // Runs on every beat.\n}\n"""

README_TEMPLATE = """# {name}\n\nThis is a KnotEngine mod. Put assets in the matching folders and enable the mod\nfrom the in-game Mods menu. Mod files override the corresponding base-game files.\n\n## Scripts\n\n- `scripts/` contains HScript/Lua scripts.\n- `pack.json` contains the mod metadata.\n- `data/`, `songs/`, `weeks/`, `images/`, `sounds/`, and other folders mirror\n  the engine's asset layout.\n\nSee `docs/TemplateScript.hx` and `docs/TemplateScript.lua` in the engine\nrepository for the complete hook reference.\n"""


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Create a KnotEngine mod skeleton")
    parser.add_argument("name", help="Mod folder name (letters, numbers, _, -)")
    parser.add_argument(
        "--output",
        default="mods",
        help="Parent directory for the mod (default: mods)",
    )
    parser.add_argument(
        "--script",
        choices=("none", "lua", "hscript", "both"),
        default="both",
        help="Script starter files to create (default: both)",
    )
    parser.add_argument("--description", default="A KnotEngine mod")
    parser.add_argument("--author", default="")
    parser.add_argument("--version", default="1.0.0")
    parser.add_argument("--force", action="store_true", help="Replace an existing mod directory")
    parser.add_argument("--zip", action="store_true", help="Also create <name>.zip beside the mod directory")
    return parser.parse_args()


def write_text(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def create_mod(args: argparse.Namespace) -> Path:
    if not MOD_NAME_RE.fullmatch(args.name):
        raise ValueError("name must contain only letters, numbers, underscores, and hyphens")

    root = Path(args.output).expanduser() / args.name
    if root.exists():
        if not args.force:
            raise FileExistsError(f"{root} already exists; use --force to replace it")
        if root.is_dir():
            shutil.rmtree(root)
        else:
            root.unlink()

    root.mkdir(parents=True)
    for directory in DIRECTORIES:
        (root / directory).mkdir()
        write_text(root / directory / ".gitkeep", "")

    pack = {
        "name": args.name,
        "description": args.description,
        "author": args.author,
        "version": args.version,
        "runsGlobally": False,
    }
    write_text(root / "pack.json", json.dumps(pack, indent=2, ensure_ascii=False) + "\n")
    write_text(root / "README.md", README_TEMPLATE.format(name=args.name))

    if args.script in ("lua", "both"):
        write_text(root / "scripts" / f"{args.name}.lua", LUA_TEMPLATE)
    if args.script in ("hscript", "both"):
        write_text(root / "scripts" / f"{args.name}.hx", HSCRIPT_TEMPLATE)

    if args.zip:
        archive = root.parent / f"{args.name}.zip"
        if archive.exists():
            archive.unlink()
        with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as output:
            for file in root.rglob("*"):
                if file.is_file() and file.name != ".gitkeep":
                    output.write(file, file.relative_to(root.parent))

    return root


def main() -> int:
    args = parse_args()
    try:
        root = create_mod(args)
    except (ValueError, FileExistsError, OSError) as error:
        print(f"create_mod: error: {error}", file=sys.stderr)
        return 1

    print(f"Created KnotEngine mod: {root}")
    if args.zip:
        print(f"Created archive: {root.with_suffix('.zip')}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
