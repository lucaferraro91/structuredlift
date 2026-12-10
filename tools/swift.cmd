@echo off
rem Swift unter Windows mit Visual-Studio-Linker. Aufruf: tools\swift.cmd test   (im Ordner StructuredliftCore)
rem Braucht: Swift-Toolchain (winget Swift.Toolchain) + Visual Studio 2022 mit C++ und Windows SDK.
setlocal
set "PATH=C:\Program Files (x86)\Microsoft Visual Studio\Installer;%PATH%"
for /f "usebackq delims=" %%i in (`vswhere -products * -latest -property installationPath`) do set "VSDIR=%%i"
call "%VSDIR%\Common7\Tools\VsDevCmd.bat" -arch=amd64 -host_arch=amd64 >nul
for /d %%v in ("%LOCALAPPDATA%\Programs\Swift\Toolchains\*") do set "SWTC=%%v"
for /d %%v in ("%LOCALAPPDATA%\Programs\Swift\Runtimes\*") do set "SWRT=%%v"
for /d %%v in ("%LOCALAPPDATA%\Programs\Swift\Platforms\*") do set "SWPF=%%v"
set "PATH=%PATH%;%SWTC%\usr\bin;%SWRT%\usr\bin"
set "SDKROOT=%SWPF%\Windows.platform\Developer\SDKs\Windows.sdk\"
cd /d "%~dp0..\StructuredliftCore"
swift %*
