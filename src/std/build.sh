#!/usr/bin/env sh
odin build -build-mode=obj -o:size -bedrock -no-entry-point -no-crt -no-thread-local -default-to-panic-allocator .
