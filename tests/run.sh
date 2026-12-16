#!/usr/bin/env sh
set -euo pipefail

SCRIPT_PATH=$(realpath "$0")
SCRIPT_DIR=$(dirname "$SCRIPT_PATH")

COMPILER="$SCRIPT_DIR/../bc"

odinc build $SCRIPT_DIR/../src -debug -sanitize:address -out:$COMPILER

odin run $SCRIPT_DIR/runner -debug -sanitize:thread -- -compiler:$COMPILER -testlib:$SCRIPT_DIR/testlib \
    $(find -name '*.tests' -type f)
