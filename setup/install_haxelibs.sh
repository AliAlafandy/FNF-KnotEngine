#!/bin/sh
set -eu

# KnotEngine Haxe library installer for Linux and macOS.
# Haxe must be installed before running this script.

if ! command -v haxe >/dev/null 2>&1 || ! command -v haxelib >/dev/null 2>&1; then
  echo "Error: haxe and haxelib are required. Install Haxe first: https://haxe.org/download/" >&2
  exit 1
fi

ROOT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$ROOT_DIR"

if [ "${KNOTENGINE_SETUP_HAXELIB:-0}" = "1" ]; then
  HAXELIB_DIR=${HAXELIB_DIR:-"$HOME/haxelib"}
  mkdir -p "$HAXELIB_DIR"
  haxelib setup "$HAXELIB_DIR"
fi

echo "Installing KnotEngine haxelibs..."

haxelib git lime https://github.com/AlafandyPorting/lime-0.7.3 main --quiet
haxelib install openfl 9.3.2 --quiet
haxelib git flixel https://github.com/AliAlafandy/flixel-alafandy master --quiet
haxelib install flixel-addons 3.2.1 --quiet
haxelib install flixel-tools 1.5.1 --quiet
haxelib install flixel-ui 2.5.0 --quiet
haxelib git hxcpp https://github.com/AlafandyPorting/hxcpp main --quiet
haxelib install hxvlc --quiet --skip-dependencies
haxelib git SScript https://github.com/AlafandyPorting/SScript main --quiet
haxelib install tjson 1.4.0 --quiet
haxelib install hxdiscord_rpc --quiet --skip-dependencies
haxelib git linc_luajit https://github.com/AlafandyPorting/linc_luajit-0.7.3 master --quiet
haxelib git flxanimate https://github.com/ShadowMario/flxanimate.git dev --quiet
haxelib install format --quiet --skip-dependencies
haxelib git moonchart https://github.com/AliAlafandy/moonchart.git main --quiet
haxelib install hxcpp-debug-server --quiet

echo "KnotEngine haxelibs installed successfully."
echo "Build with: lime test windows -debug  (or linux/mac)"
