#!/usr/bin/env sh

SCRIPT_PATH=$(realpath "$0")
SCRIPT_DIR=$(dirname "$SCRIPT_PATH")

odin build \
    -build-mode=obj \
    -target:linux_amd64 \
    -o:size \
    -bedrock \
    -no-entry-point \
    -no-crt \
    -no-thread-local \
    -no-rpath \
    -reloc-mode:static \
    -default-to-panic-allocator \
    -use-single-module \
    -source-code-locations:filename \
    -out:$SCRIPT_DIR/std.o \
    $SCRIPT_DIR
