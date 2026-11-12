#!/usr/bin/env sh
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
    .
