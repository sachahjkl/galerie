@echo off
rem Shortcut: build.bat [debug|release] is galerietool build.
rem Every other step: build\galerietool.exe <command> (help lists them).
cd /d "%~dp0"
if not exist build mkdir build
formula build --emit obj --target windows --collection trame=ext/trame/src --collection vendor=ext/trame/vendor tools\galerietool -o build\galerietool.obj
if errorlevel 1 exit /b 1
lld-link build\galerietool.obj kernel32.lib user32.lib advapi32.lib shell32.lib ws2_32.lib bcrypt.lib ole32.lib winhttp.lib shlwapi.lib ntdll.lib psapi.lib /SUBSYSTEM:CONSOLE /OUT:build\galerietool.exe
if errorlevel 1 exit /b 1
del /q build\galerietool.obj
build\galerietool.exe build %*
