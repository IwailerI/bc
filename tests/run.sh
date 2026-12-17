#!/usr/bin/env sh
set -euo pipefail

DEBUG_FLAG=""

for arg in "$@"; do
    if [ "$arg" = "-debug" ]; then
        DEBUG_FLAG="-debug"
    fi
done

SCRIPT_PATH=$(realpath "$0")
SCRIPT_DIR=$(dirname "$SCRIPT_PATH")

COMPILER="$SCRIPT_DIR/../bc"

# Compile STD just in case.
$SCRIPT_DIR/../src/std/build.sh

odin build $SCRIPT_DIR/../src -collection:src=$SCRIPT_DIR/../src -debug -sanitize:address -out:$COMPILER

odin run $SCRIPT_DIR/runner -sanitize:thread $DEBUG_FLAG -- -compiler:$COMPILER -testlib:$SCRIPT_DIR/testlib \
    $(find -name '*.tests' -type f)
