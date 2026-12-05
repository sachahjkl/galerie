#!/usr/bin/env bash
# Shortcut: ./build.sh [debug|release] is galerietool build.
# Every other step: ./build/galerietool <command> (help lists them).
cd "$(dirname "$0")" && mkdir -p build && formula build --emit-obj --collection trame=ext/gui_toolkit/src --collection vendor=ext/gui_toolkit/vendor tools/galerietool -o build/galerietool.o && cc -no-pie build/galerietool.o -lm -ldl -lpthread -o build/galerietool && rm -f build/galerietool.o && exec ./build/galerietool build "$@"
