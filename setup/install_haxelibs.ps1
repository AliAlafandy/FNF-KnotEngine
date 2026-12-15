$ErrorActionPreference = 'Stop'

# KnotEngine Haxe library installer for PowerShell.
# Haxe must be installed before running this script.

if (-not (Get-Command haxe -ErrorAction SilentlyContinue)) {
    throw 'Haxe is not installed. Install it from https://haxe.org/download/'
}
if (-not (Get-Command haxelib -ErrorAction SilentlyContinue)) {
    throw 'haxelib was not found in PATH. Reopen PowerShell after installing Haxe.'
}

$root = $null
$scriptDirectory = $PSScriptRoot

# $PSScriptRoot is empty when the script body is pasted into PowerShell or
# evaluated through a pipe. Fall back to the current directory in that case.
if ([string]::IsNullOrWhiteSpace($scriptDirectory)) {
    $invokedPath = $MyInvocation.MyCommand.Path
    if (-not [string]::IsNullOrWhiteSpace($invokedPath)) {
        $scriptDirectory = Split-Path -Parent $invokedPath
    }
}

if (-not [string]::IsNullOrWhiteSpace($scriptDirectory)) {
    $root = Split-Path -Parent $scriptDirectory
}
else {
    $currentDirectory = (Get-Location).Path
    if (Test-Path (Join-Path $currentDirectory 'Project.xml')) {
        $root = $currentDirectory
    }
    elseif (Test-Path (Join-Path (Split-Path -Parent $currentDirectory) 'Project.xml')) {
        $root = Split-Path -Parent $currentDirectory
    }
    else {
        throw 'Could not find KnotEngine root. Run this script from the repository root or setup folder.'
    }
}
Set-Location $root

function Invoke-Haxelib {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)
    Write-Host ('> haxelib ' + ($Arguments -join ' '))
    & haxelib @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "haxelib failed with exit code $LASTEXITCODE"
    }
}

Write-Host 'Installing KnotEngine haxelibs...'

Invoke-Haxelib @('git', 'lime', 'https://github.com/AlafandyPorting/lime-0.7.3', 'main', '--quiet')
Invoke-Haxelib @('install', 'openfl', '9.3.2', '--quiet')
Invoke-Haxelib @('git', 'flixel', 'https://github.com/AliAlafandy/flixel-alafandy', 'master', '--quiet')
Invoke-Haxelib @('install', 'flixel-addons', '3.2.1', '--quiet')
Invoke-Haxelib @('install', 'flixel-tools', '1.5.1', '--quiet')
Invoke-Haxelib @('install', 'flixel-ui', '2.5.0', '--quiet')
Invoke-Haxelib @('git', 'hxcpp', 'https://github.com/AlafandyPorting/hxcpp', 'main', '--quiet')
Invoke-Haxelib @('install', 'hxvlc', '--quiet', '--skip-dependencies')
Invoke-Haxelib @('git', 'SScript', 'https://github.com/AlafandyPorting/SScript', 'main', '--quiet')
Invoke-Haxelib @('install', 'tjson', '1.4.0', '--quiet')
Invoke-Haxelib @('install', 'hxdiscord_rpc', '--quiet', '--skip-dependencies')
Invoke-Haxelib @('git', 'linc_luajit', 'https://github.com/AlafandyPorting/linc_luajit-0.7.3', 'master', '--quiet')
Invoke-Haxelib @('git', 'flxanimate', 'https://github.com/ShadowMario/flxanimate.git', 'dev', '--quiet')
Invoke-Haxelib @('install', 'format', '--quiet', '--skip-dependencies')
Invoke-Haxelib @('git', 'moonchart', 'https://github.com/AliAlafandy/moonchart.git', 'main', '--quiet')
Invoke-Haxelib @('install', 'hxcpp-debug-server', '--quiet')

Write-Host ''
Write-Host 'KnotEngine haxelibs installed successfully.' -ForegroundColor Green
Write-Host 'Build with: lime test windows -debug'
