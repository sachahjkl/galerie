#!/usr/bin/env bash
# Shortcut: ./build.sh [release] is galerietool build.
# Every other step: odin run tools/galerietool -collection:gt=ext/gui_toolkit/src -out:build/galerietool -- <command> (help lists them).
cd "$(dirname "$0")" && mkdir -p build && exec odin run tools/galerietool -collection:gt=ext/gui_toolkit/src -out:build/galerietool -keep-executable -- build "$@"
