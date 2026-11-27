@echo off
rem Shortcut: build.bat [release] is galerietool build.
rem Every other step: odin run tools/galerietool -collection:gt=ext/gui_toolkit/src -out:build/galerietool -- <command> (help lists them).
cd /d "%~dp0"
if not exist build mkdir build
odin run tools/galerietool -collection:gt=ext/gui_toolkit/src -out:build/galerietool -keep-executable -- build %*
