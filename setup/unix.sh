#!/bin/sh
# SETUP FOR MAC AND LINUX SYSTEMS!!!
# Haxe must be installed before running this script.

set -eu
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "$SCRIPT_DIR/install_haxelibs.sh"
