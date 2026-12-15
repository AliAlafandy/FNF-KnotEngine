@echo off
setlocal
color 0a

where haxe >nul 2>nul
if errorlevel 1 (
    echo Error: Haxe is not installed.
    echo Install it from https://haxe.org/download/
    exit /b 1
)
where haxelib >nul 2>nul
if errorlevel 1 (
    echo Error: haxelib was not found in PATH.
    exit /b 1
)

cd /d "%~dp0.."
echo Installing KnotEngine haxelibs...
echo.

haxelib git lime https://github.com/AlafandyPorting/lime-0.7.3 main --quiet
if errorlevel 1 goto :failed
haxelib install openfl 9.3.2 --quiet
if errorlevel 1 goto :failed
haxelib git flixel https://github.com/AliAlafandy/flixel-alafandy master --quiet
if errorlevel 1 goto :failed
haxelib install flixel-addons 3.2.1 --quiet
if errorlevel 1 goto :failed
haxelib install flixel-tools 1.5.1 --quiet
if errorlevel 1 goto :failed
haxelib install flixel-ui 2.5.0 --quiet
if errorlevel 1 goto :failed
haxelib git hxcpp https://github.com/AlafandyPorting/hxcpp main --quiet
if errorlevel 1 goto :failed
haxelib install hxvlc --quiet --skip-dependencies
if errorlevel 1 goto :failed
haxelib git SScript https://github.com/AlafandyPorting/SScript main --quiet
if errorlevel 1 goto :failed
haxelib install tjson 1.4.0 --quiet
if errorlevel 1 goto :failed
haxelib install hxdiscord_rpc --quiet --skip-dependencies
if errorlevel 1 goto :failed
haxelib git linc_luajit https://github.com/AlafandyPorting/linc_luajit-0.7.3 master --quiet
if errorlevel 1 goto :failed
haxelib git flxanimate https://github.com/ShadowMario/flxanimate.git dev --quiet
if errorlevel 1 goto :failed
haxelib install format --quiet --skip-dependencies
if errorlevel 1 goto :failed
haxelib git moonchart https://github.com/AliAlafandy/moonchart.git main --quiet
if errorlevel 1 goto :failed
haxelib install hxcpp-debug-server --quiet
if errorlevel 1 goto :failed

echo.
echo KnotEngine haxelibs installed successfully.
echo Build with: lime test windows -debug
exit /b 0

:failed
echo.
echo Dependency installation failed. Check the error above.
exit /b 1
