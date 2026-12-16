#  Copyright (C) 2021-2022 Mark Roszko <mark.roszko@gmail.com>
#  Copyright (C) 2021-2022 KiCad Developers
#
#  This program is free software; you can redistribute it and/or modify
#  it under the terms of the GNU General Public License as published by
#  the Free Software Foundation; either version 2 of the License, or
#  (at your option) any later version.
#
#  This program is distributed in the hope that it will be useful,
#  but WITHOUT ANY WARRANTY; without even the implied warranty of
#  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#  GNU General Public License for more details.
#
#  You should have received a copy of the GNU General Public License
#  along with this program; if not, write to the Free Software
#  Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston,
#  MA 02110-1301, USA.

##
# KiCad Powershell Windows Build Assistant
#
# Note, options in brackets [] are optional
#  Usage:
#   Configure/set the vcpkg path, OPTIONAL
#   Otherwise will checkout vcpkg inside the win-builder folder
#   ./build.ps1 -Config -VcpkgPath="path to vcpkg"
#
#   Checkout any required tools
#   ./build.ps1 -Init
#
#   Checkout any required tools, setup build environment variables
#   ./build.ps1 -Env [-Arch x64]
#
#   Rebuilds vcpkg dependencies (if updated)
#   ./build.ps1 -Vcpkg [-Latest] [-Arch x64]
#
#   Triggers a build
#   ./build.ps1 -Build [-Latest] [-Arch x64] [-BuildType Release]
#
#   Triggers a package operation
#   ./build.ps1 -PreparePackage [-Arch x64] [-BuildType Release] [-Lite] [-IncludeDebugSymbols]
#
#   Triggers a package operation
#   ./build.ps1 -Package [-PackType Nsis] [-Arch x64] [-BuildType Release] [-Lite] [-IncludeDebugSymbols]
#
#   Triggers a msix assets generation
#   ./build.ps1 -MsixAssets
#
#   IncludeDebugSymbols will include PDBs (off by default)
#   Lite will build the light version of the installer (no libraries)
##

#  Copyright (C) 2021-2022 Mark Roszko <mark.roszko@gmail.com>
#  Copyright (C) 2021-2022 KiCad Developers

param(
    [Parameter(Position = 0, Mandatory=$True, ParameterSetName="config")]
    [Switch]$Config,

    [Parameter(Position = 0, Mandatory=$True, ParameterSetName="init")]
    [Switch]$Init,

    [Parameter(Position = 0, Mandatory=$True, ParameterSetName="env")]
    [Switch]$Env,

    [Parameter(Position = 0, Mandatory=$True, ParameterSetName="build")]
    [Switch]$Build,

    [Parameter(Position = 0, Mandatory=$True, ParameterSetName="vcpkg")]
    [Switch]$Vcpkg,

    [Parameter(Position = 0, Mandatory=$True, ParameterSetName="package")]
    [Switch]$Package,
    
    [Parameter(Position = 0, Mandatory=$True, ParameterSetName="preparepackage")]
    [Switch]$PreparePackage,

    [Parameter(Position = 0, Mandatory=$True, ParameterSetName="msixassets")]
    [Switch]$MsixAssets,

    [Parameter(Mandatory=$True, ParameterSetName="msixassets")]
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [string]$Version,

    [Parameter(Mandatory=$False, ParameterSetName="build")]
    [Parameter(Mandatory=$False, ParameterSetName="vcpkg")]
    [Switch]$Latest,

    [Parameter(Mandatory=$False, ParameterSetName="env")]
    [Parameter(Mandatory=$False, ParameterSetName="build")]
    [Parameter(Mandatory=$False, ParameterSetName="vcpkg")]
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [ValidateSet('x86', 'x64', 'arm64', 'arm')]
    [string]$Arch = 'x64',

    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [ValidateSet('nsis', 'msix')]
    [string]$PackType = 'nsis',
    
    [Parameter(Mandatory=$False, ParameterSetName="build")]
    [Parameter(Mandatory=$False, ParameterSetName="vcpkg")]
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    # NOTE Change to your build config
    [string]$BuildConfigName = 'kicad-hq',

    [Parameter(Mandatory=$False, ParameterSetName="build")]
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [ValidateSet('Release', 'Debug')]
    [string]$BuildType = 'Release',

    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [switch]$DebugSymbols,

    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [switch]$IncludeVcpkgDebugSymbols,

    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [switch]$Lite,
    
    [Parameter(Mandatory=$False, ParameterSetName="build")]
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [switch]$Portable,

    # 跳过 Copilot 模块构建（注入 -DSKIP_BUILD_COPILOT=ON）
    [Parameter(Mandatory=$False, ParameterSetName="build")]
    [switch]$SkipCopilot,

    # 关闭 KiCad 的 wxPython 脚本支持（注入 -DKICAD_SCRIPTING_WXPYTHON=OFF）
    [Parameter(Mandatory=$False, ParameterSetName="build")]
    [switch]$NoWxPython,

    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [bool]$Prepare = $True,
    
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [switch]$Sign,
    
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [bool]$SignAKV = $False,
    
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [string]$AKVAppId = "",

    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [string]$AKVAppSecret = "",

    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [string]$AKVTenantId = "",

    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [string]$AKVCertName = "",

    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [string]$AKVUrl = "",
    
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [bool]$PostCleanup = $False,
    
    [Parameter(Mandatory=$False, ParameterSetName="package")]
    [Parameter(Mandatory=$False, ParameterSetName="preparepackage")]
    [bool]$SentryArtifact = $False,
    
    [Parameter(Mandatory=$False, ParameterSetName="config")]
    [string]$VcpkgPath = "",
    
    [Parameter(Mandatory=$False, ParameterSetName="config")]
    [bool]$UseMsvcCmake = $True,
    
    [Parameter(Mandatory=$False, ParameterSetName="config")]
    [string]$SentryDsn = ""
)

Import-Module $PSScriptRoot\KiBuild -Force -DisableNameChecking


###
## Base setup
###

$vcpkgCommit = "06a7fdd564234908731c59ac46a624f808e87b1c";

$cmakeFolder = 'cmake-3.27.1-windows-x86_64'
$cmakeDownload = 'https://github.com/Kitware/CMake/releases/download/v3.27.1/cmake-3.27.1-windows-x86_64.zip'
$cmakeChecksum = "664FE1655999F0B693D1E64DDB430191C727AB0A03DC1DA7278F291172E1E04E"

$ninjaFolder = 'ninja-win'
$ninjaDownload = 'https://github.com/ninja-build/ninja/releases/download/v1.11.1/ninja-win.zip'
$ninjaChecksum = "524B344A1A9A55005EAF868D991E090AB8CE07FA109F1820D40E74642E289ABC"

$vswhereDownload = 'https://github.com/microsoft/vswhere/releases/download/2.8.4/vswhere.exe'
$vswhereChecksum = "E50A14767C27477F634A4C19709D35C27A72F541FB2BA5C3A446C80998A86419"

$swigwinFolder = "swigwin-4.1.1"
$swigwinDownload = "https://github.com/user-attachments/files/16921684/swigwin-4.1.1.zip"
$swigwinChecksum = "5af8dc2df5eb4d38663d875d035cd4868f08c43a6100edfbd8d6ae53d61ae1b9"

$nsisFolderName = "nsis-3.08"
$nsisDownload = "https://sourceforge.net/projects/nsis/files/NSIS%203/3.08/nsis-3.08.zip/download"
$nsisChecksum = "1BB9FC85EE5B220D3869325DBB9D191DFE6537070F641C30FBB275C97051FD0C"

$gettextFolderName = "gettext0.21-iconv1.16-static-64"
$gettextDownload = "https://github.com/mlocati/gettext-iconv-windows/releases/download/v0.21-v1.16/gettext0.21-iconv1.16-static-64.zip"
$gettextChecksum = "721395C2E057EEED321F0C793311732E57CB4FA30D5708672A13902A69A77D43"

$doxygenDownload = "https://sourceforge.net/projects/doxygen/files/rel-1.9.3/doxygen-1.9.3.windows.x64.bin.zip/download?use_mirror=pilotfiber"
$doxygenChecksum = "575B1A27CB907675D24F2C348A4D95D9CDD6A2000F6A8D8BFC4C3A20B2E120F5"
$doxygenFolderName = "doxygen-1.9.3.windows.x64.bin"

$s5cmdDownload = "https://github.com/peak/s5cmd/releases/download/v1.4.0/s5cmd_1.4.0_Windows-64bit.zip"
$s5cmdChecksum = "085CCD677662C0B4EEA00325AAF04CE62B920D2A37F313AF9616ACE7DDDA537E"
$s5cmdFolderName = "s5cmd_1.4.0_Windows-64bit"

$sentryCliDownload = 'https://github.com/getsentry/sentry-cli/releases/download/1.74.3/sentry-cli-Windows-x86_64.exe'
$sentryCliChecksum = "0D2F372D98F53EA4D4DF26161F1F821D5322B00A0227CE84EC939BF271C720AD"


$7zaFolderName = "7z2501-extra"
$7zaArchiveName = "$7zaFolderName.zip"

$pythonEmbedVersion = "3.13.2"
$pythonEmbedAmd64FolderName = "python-$pythonEmbedVersion-embed-amd64"
$pythonEmbedAmd64Download = "https://www.python.org/ftp/python/$pythonEmbedVersion/python-$pythonEmbedVersion-embeddable-amd64.zip"
$pythonEmbedAmd64Checksum = "5E47BD2733E351C337463976C9B36764C790FB28C6E5ADF0984D451D3AFFD737"

Init-Paths $PSScriptRoot
$BuilderPaths = Get-BuilderPaths

$swigWinPath = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $swigwinFolder
$gettextPath = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath "/$gettextFolderName/bin"
$doxygenPath = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $doxygenFolderName
$nsisPath = Join-Path -Path (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $nsisFolderName) -ChildPath "bin/"

$azureSignToolVersion = "3.0.0"
$azureSignToolPath = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath "azuresigntool-$azureSignToolVersion"

$env:Path = $swigWinPath+";"+$gettextPath+";"+$nsisPath+";"+$doxygenPath+";"+$env:PATH


# Use TLS1.2 by force in case of older powershell
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# Force git output to go to stdout or else powershell eats it and doesn't show us it
$env:GIT_REDIRECT_STDERR='2>&1'


###
# Load and handle Config
###
$settingsPath = Join-Path -Path $PSScriptRoot -ChildPath "settings.json"

$settingDefault = @{
    VcpkgPath = ''
    VcpkgPlatformToolset = 'v143'
    VsVersionMin = '16.0'
    VsVersionMax = '17.99'
    SignSubjectName = '深圳华秋电子有限公司'
    UseMsvcCmake = $True
    SentryDsn = ''
}

$settingsSaved = @{}
if ( Test-Path $settingsPath ) {
    Write-Host "Loading settings from $settingsPath"

    $settingsObj = Get-Content -Path $settingsPath | ConvertFrom-Json

    Write-Host "-----"
    $settingsObj.psobject.properties | Foreach {
        $settingsSaved[$_.Name] = $_.Value
        Write-Host "$($_.Name): $($_.Value)"
    }
    Write-Host "-----"
} else {
    Write-Host "Existing settings not found" -ForegroundColor DarkYellow
}


###
# Load release if set
###

$buildConfigured = $false
$buildConfig = @{}
$buildConfigsPath = Join-Path -Path $PSScriptRoot -ChildPath "\build-configs"

if( $BuildConfigName ) {
    $buildConfigPath = Join-Path -Path $buildConfigsPath -ChildPath "$BuildConfigName.json"
    
    if ( -Not (Test-Path $buildConfigPath) ) {
        Write-Error "Build Config ""$BuildConfigName"" not found"
        Exit [ExitCodes]::ReleaseDoesNotExit
    }
    
    $buildConfig = Get-Content -Path $buildConfigPath | ConvertFrom-Json
    $BuildConfigName = $true

    Write-Host "Loaded release config $($buildConfig.name)" -ForegroundColor Yellow
}


$settings = Merge-HashTable -Default $settingDefault -Uppend $settingsSaved


# Set VCPKG Platform Toolset
$env:VCPKG_PLATFORM_TOOLSET = $settings.VcpkgPlatformToolset


###
# Setup aliases to shorten accessing tools
##

function Set-Aliases()
{
    Write-Host "Configuring tool aliases"
    if( -not (Test-Path alias:vcpkg ) )
    {
        if( $settings.VcpkgPath -ne "" )
        {
            $tmp = Join-Path -Path $settings.VcpkgPath -ChildPath "vcpkg.exe"
            Set-Alias vcpkg $tmp -Option AllScope -Scope Global
        }
    }

    if( -not (Test-Path alias:vswhere ) )
    {
        $tmp = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath "vswhere.exe"
        Set-Alias vswhere $tmp -Option AllScope -Scope Global
    }
    
    if( -not $settings.UseMsvcCmake )
    {
        if( -not (Test-Path alias:cmake ) )
        {
            $cmakeBin = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath "$cmakeFolder/bin"
            $cmakeExe = Join-Path -Path $cmakeBin -ChildPath "cmake.exe"
            $env:Path = $cmakeBin+";"+$env:Path;
            Set-Alias cmake $cmakeExe -Option AllScope -Scope Global
        }
        
        if( -not (Test-Path alias:ninja ) )
        {
            $ninjaBin = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath "$ninjaFolder"
            $ninjaExe = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath "$ninjaFolder/ninja.exe"
            $env:NINJA_PATH = $ninjaExe;
            $env:Path = $ninjaBin+";"+$env:Path;
            Set-Alias ninja $ninjaExe -Option AllScope -Scope Global
        }
    }


    if( -not (Test-Path alias:makensis ) )
    {
        $tmp = Join-Path -Path (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $nsisFolderName) -ChildPath "bin/makensis.exe"
        Set-Alias makensis $tmp -Option AllScope -Scope Global
    }
    
    if( -not (Test-Path alias:7za ) )
    {
        $tmp = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath "$7zaFolderName/7za.exe"
        Set-Alias 7za $tmp -Option AllScope -Scope Global
    }

    if( -not (Test-Path alias:sentry-cli ) )
    {
        $tmp = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath "sentry-cli.exe"
        Set-Alias sentry-cli $tmp -Option AllScope -Scope Global
    }
    
    if( -not (Test-Path alias:azuresigntool ) )
    {
        $tmp = Join-Path -Path $azureSignToolPath -ChildPath "azuresigntool.exe"
        Set-Alias azuresigntool $tmp -Option AllScope -Scope Global
    }
    
    if( -not (Test-Path alias:s5cmd ) )
    {
        $tmp = Join-Path -Path (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $s5cmdFolderName) -ChildPath "s5cmd.exe"
        Set-Alias s5cmd $tmp -Option AllScope -Scope Global
    }
}

## Invoke it
Set-Aliases

###
# General functions
##
function Get-Source-Path([string]$subfolder) {
    return Join-Path -Path $BuilderPaths.BuildRoot -ChildPath $subfolder
}


function Build-Library-Source {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = 'Release',
        [string]$libraryFolderName
    )

    Push-Location (Get-Source-Path $libraryFolderName)

    Set-MSVCEnvironment -Arch $arch -VersionMin $settings.VsVersionMin -VersionMax $settings.VsVersionMax

    $buildName = Get-Build-Name -Arch $arch -BuildType $buildType
    $installPath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath "$buildName/"

    $cmakeBuildFolder = "build/$buildName"
    $generator = "Ninja"

    & {
        $ErrorActionPreference = 'SilentlyContinue'
        cmake -G $generator `
            -B $cmakeBuildFolder `
            -S .  `
            -DCMAKE_INSTALL_PREFIX="$installPath" `
            -DCMAKE_RULE_MESSAGES:BOOL="OFF" `
            -DCMAKE_VERBOSE_MAKEFILE:BOOL="OFF"
    }

    if ($LastExitCode -ne 0) {
        Write-Error "Failure generating cmake"
        Pop-Location
        Exit [ExitCodes]::CMakeGenerationFailure
    }

    Write-Host "Configured $libraryFolderName" -ForegroundColor Green
    Pop-Location
}


function Install-Library {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = 'Release',
        [string]$libraryFolderName
    )

    Push-Location (Get-Source-Path $libraryFolderName)
    
    Set-MSVCEnvironment -Arch $arch -VersionMin $settings.VsVersionMin -VersionMax $settings.VsVersionMax

    $buildName = Get-Build-Name -Arch $arch -BuildType $buildType

    $cmakeBuildFolder = "build/$buildName"

    Write-Host "Installing $libraryFolderName to output" -ForegroundColor Yellow
    & {
        $ErrorActionPreference = 'SilentlyContinue'
        
        # Only build explicitly for kicad-symbols
        if ($libraryFolderName -eq "kicad-symbols") {
            Write-Host "Running cmake build for $libraryFolderName" -ForegroundColor Cyan
            cmake --build $cmakeBuildFolder > $null
            if ($LastExitCode -ne 0) { return }
        }

        cmake --install $cmakeBuildFolder > $null
    }

    if ($LastExitCode -ne 0) {
        Write-Error "Failure with cmake install"
        Pop-Location
        Exit [ExitCodes]::CMakeInstallFailure
    }

    Pop-Location
}

function Install-Kicad {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = 'Release',
        [Parameter(Mandatory=$False)]
        [string]$installPath = ''
    )

    Set-MSVCEnvironment -Arch $arch -VersionMin $settings.VsVersionMin -VersionMax $settings.VsVersionMax

    $buildName = Get-Build-Name -Arch $arch -BuildType $buildType

    #step down into kicad folder
    Push-Location (Get-Source-Path kicad)

    $cmakeBuildFolder = "build/$buildName"

    Write-Host "Invoking cmake install" -ForegroundColor Yellow
    & {
        $ErrorActionPreference = 'SilentlyContinue'
        if( $installPath ) {
            cmake --install $cmakeBuildFolder --prefix $installPath > $null
        } else {
            cmake --install $cmakeBuildFolder > $null
        }
    }

    if ($LastExitCode -ne 0) {
        Write-Error "Failure with cmake install"
        Pop-Location
        Exit [ExitCodes]::CMakeInstallFailure
    } else {
        Write-Host "Install success" -ForegroundColor Green
    }

    #restore path
    Pop-Location
}

function Build-Kicad {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = 'Release',
        [Parameter(Mandatory=$False)]
        [bool]$fresh = $False,
        [Parameter(Mandatory=$False)]
        [bool]$portable = $False
    )

    $buildName = Get-Build-Name -Arch $arch -BuildType $buildType

    #step down into kicad folder
    Push-Location (Get-Source-Path kicad)

    Set-MSVCEnvironment -Arch $arch -VersionMin $settings.VsVersionMin -VersionMax $settings.VsVersionMax

    $cmakeBuildFolder = "build/$buildName"
    $generator = "Ninja"

    #delete the old build folder https://gitlab.com/kicad/code/kicad.git
    if($fresh) {
        Remove-Item $cmakeBuildFolder -Recurse -ErrorAction SilentlyContinue
    }


    $installPath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath "$buildName/"
    $toolchainPath = Join-Path -Path $settings["VcpkgPath"] -ChildPath "/scripts/buildsystems/vcpkg.cmake"
    $installPdbPath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath "$buildName-pdb"

    Write-Host "Starting build"
    Write-Host "arch: $arch"
    Write-Host "buildType: $buildType"
    Write-Host "Configured install directory: $installPath"
    Write-Host "Vcpkg Path: $toolchainPath"

    Set-Aliases

    $msvcInfo = & vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Failed to find a suitable MSVC installation."
        exit 1
    }

    $vcInstallDir = Join-Path $msvcInfo "VC"
    $cCompilerPath = Join-Path $vcInstallDir "Tools\MSVC\*\bin\Hostx64\x64\cl.exe"
    $cxxCompilerPath = $cCompilerPath.Replace("cl.exe", "cl.exe")

    $cCompilerPath = (Resolve-Path $cCompilerPath).Path
    $cxxCompilerPath = (Resolve-Path $cxxCompilerPath).Path

    if (-not (Test-Path $cCompilerPath) -or -not (Test-Path $cxxCompilerPath)) {
        Write-Host "Unable to locate C/C++ compilers at the specified paths."
        exit 1
    }


    $cmakeArgs = @(
        '-G',
        $generator,
        '-B',
        $cmakeBuildFolder,
        '-Wno-dev',
        '--fresh',
        "-DCMAKE_BUILD_TYPE=$buildType",
        "-DCMAKE_TOOLCHAIN_FILE=$toolchainPath",
        "-DCMAKE_INSTALL_PREFIX=$installPath",
        "-DCMAKE_PDB_OUTPUT_DIRECTORY=$installPdbPath",
        "-DCMAKE_MAKE_PROGRAM=$env:NINJA_PATH",
        '-DKICAD_BUILD_QA_TESTS=OFF',
        '-DKICAD_BUILD_I18N=ON',
        '-DKICAD_WIN32_DPI_AWARE=ON',
        '-DVCPKG_MANIFEST_MODE=ON',
        "-DKICAD_RUN_FROM_BUILD_DIR=1"
    )

    # build-config 可选段，例如 "cmake": { "SKIP_BUILD_COPILOT": "ON" }
    # 将配置中的键值原样透传为 -D<NAME>=<VALUE>
    if( $buildConfig.PSObject.Properties.Match("cmake").Count -gt 0 ) {
        $buildConfig.cmake.PSObject.Properties | ForEach-Object {
            $cmakeArgs += "-D$($_.Name)=$($_.Value)"
        }
    }

    # CLI 开关：跳过 Copilot 模块
    if( $skipCopilot ) {
        $cmakeArgs += '-DSKIP_BUILD_COPILOT=ON'
    }
    
    if ($portable) {
        Write-Host "Building in Portable mode" -ForegroundColor Cyan
        $cmakeArgs += '-DIS_PORTABLE=ON'
    }

    # KICAD_SCRIPTING_WXPYTHON：默认 ON，除非 -NoWxPython 或 build-config 已显式声明
    $wxPythonSet = $noWxPython
    if( $buildConfig.PSObject.Properties.Match("cmake").Count -gt 0 -and `
        $buildConfig.cmake.PSObject.Properties.Name -contains "KICAD_SCRIPTING_WXPYTHON" ) {
        $wxPythonSet = $true
    }
    if( $noWxPython ) {
        $cmakeArgs += '-DKICAD_SCRIPTING_WXPYTHON=OFF'
    }

    if( $arch -ne [Arch]::arm64 -and -not $wxPythonSet ) {
        $cmakeArgs += '-DKICAD_SCRIPTING_WXPYTHON=ON';
        if( $settings.SentryDsn -ne "" ) {
            $cmakeArgs += '-DKICAD_USE_SENTRY=ON';
            $cmakeArgs += "-DKICAD_SENTRY_DSN=$($settings.SentryDsn)";
        }
    }
    else {
        $hostArch = Get-HostArch

        if( $hostArch -ne $arch ) {
            # this is a hack required to cross compile arm64
            # since lemon.exe in the build tree must be run to generate the compilable grammer
            # so you must run a native compile first
            # TODO consider doing a offshoot targeted compile of the lemon target on the host arch
            $hostArchBuildName = Get-Build-Name -Arch $hostArch -BuildType $buildType
            $hostArchcmakeBuildFolder = "build/$hostArchBuildName"
            $lemonPath = Join-Path -Path $hostArchcmakeBuildFolder -ChildPath "thirdparty/lemon/lemon.exe"
            $cmakeArgs += "-DLEMON_EXE=$lemonPath";
        }
    }

    $cmakeArgs += '-S';
    $cmakeArgs += '.';
    # ignore cmake dumping to stderr
    # the boost warnings will cause it to treat it as a failed command
    & cmake $cmakeArgs  2>&1

    if ($LastExitCode -ne 0) {
        Write-Error "Failure generating cmake"
        Pop-Location
        Exit [ExitCodes]::CMakeGenerationFailure
    } else {
        Write-Host "Invoking cmake build" -ForegroundColor Yellow

        & {
            $ErrorActionPreference = 'SilentlyContinue'
            cmake --build $cmakeBuildFolder -j 2>&1 | % ToString
        }

        if ($LastExitCode -ne 0) {
            Write-Error "Failure with cmake build"
            Pop-Location
            Exit [ExitCodes]::CMakeBuildFailure
        } else {
            Write-Host "Build complete" -ForegroundColor Green
        }
    }

    #restore path
    Pop-Location
}

function script:Get-Source-Repo ([string] $sourceKey, [string] $defaultRepo) {
    if(  $buildConfig.sources.PSObject.Properties.Match($sourceKey) )
    {
        if( $buildConfig.sources.$sourceKey.PSobject.Properties.Name -contains "repo" )
        {
            return $buildConfig.sources.$sourceKey.repo
        }    
    }
    return $defaultRepo
}

function script:Get-Source-Ref ([string] $sourceKey) {
    if(  $buildConfig.sources.PSObject.Properties.Match($sourceKey) )
    {
        return $buildConfig.sources.$sourceKey.ref
    }
    else {
        return ""
    }
}

function Start-Build {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = 'Release',
        [Parameter(Mandatory=$False)]
        [bool]$latest = $False,
        [Parameter(Mandatory=$False)]
        [bool]$portable = $False,
        [Parameter(Mandatory=$False)]
        [bool]$skipCopilot = $False,
        [Parameter(Mandatory=$False)]
        [bool]$noWxPython = $False
    )

    # NOTE Change to your own fork
    Get-Source -url https://gitlab.com/kicad-hq/kicad.git `
               -dest (Get-Source-Path kicad) `
               -sourceType git `
               -latest $latest `
               -ref (Get-Source-Ref -sourceKey "kicad")

    # If portable, we do not need the libraries
    if (-not $portable) {
        Get-Source -url https://gitlab.com/kicad/libraries/kicad-symbols.git `
                   -dest (Get-Source-Path kicad-symbols) `
                   -sourceType git `
                   -latest $latest `
                   -ref (Get-Source-Ref -sourceKey "symbols")

        Get-Source -url https://gitlab.com/kicad/libraries/kicad-footprints.git `
                   -dest (Get-Source-Path kicad-footprints) `
                   -sourceType git `
                   -latest $latest `
                   -ref (Get-Source-Ref -sourceKey "footprints")

        Get-Source -url https://gitlab.com/kicad/libraries/kicad-packages3D.git `
                   -dest (Get-Source-Path kicad-packages3D) `
                   -sourceType git `
                   -latest $latest `
                   -ref (Get-Source-Ref -sourceKey "3dmodels")

        Get-Source -url https://gitlab.com/kicad/libraries/kicad-templates.git `
                   -dest (Get-Source-Path kicad-templates) `
                   -sourceType git `
                   -latest $latest `
                   -ref (Get-Source-Ref -sourceKey "templates")
    }
    
    Build-KiCad -arch $arch -buildType $buildType -portable $portable
}


function Start-Init {
    # The progress bar slows down download performance by absurd amounts, turn it off
    $ProgressPreference = 'SilentlyContinue'

    if( -Not $settings.UseMsvcCmake )
    {
        Get-Tool -ToolName "CMake" `
                 -Url $cmakeDownload `
                 -DestPath (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $cmakeFolder) `
                 -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "cmake.zip") `
                 -Checksum $cmakeChecksum `
                 -ExtractZip $true `
                 -ZipRelocate $False `
                 -ExtractInSupportRoot $True

        Get-Tool -ToolName "Ninja" `
                 -Url $ninjaDownload `
                 -DestPath (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $ninjaFolder) `
                 -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "ninja.zip") `
                 -Checksum $ninjaChecksum `
                 -ExtractZip $true `
                 -ZipRelocate $False `
                 -ExtractInSupportRoot $False
    }

    Get-Tool -ToolName "swigwin" `
             -Url $swigwinDownload `
             -DestPath (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $swigwinFolder) `
             -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "$swigwinFolder.zip") `
             -Checksum $swigwinChecksum `
             -ExtractZip $true `
             -ExtractInSupportRoot $True

    Get-Tool -ToolName "doxygen" `
             -Url $doxygenDownload `
             -DestPath (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $doxygenFolderName) `
             -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "$doxygenFolderName.zip") `
             -Checksum $doxygenChecksum `
             -ExtractZip $true `
             -ExtractInSupportRoot $False

    Get-Tool -ToolName "nsis" `
             -Url $nsisDownload `
             -DestPath (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $nsisFolderName) `
             -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "nsis.zip") `
             -Checksum $nsisChecksum `
             -ExtractZip $true `
             -ExtractInSupportRoot $True

    Get-Tool -ToolName "vswhere" `
             -Url $vswhereDownload `
             -DestPath ($BuilderPaths.SupportRoot+'vswhere.exe') `
             -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "vswhere.exe") `
             -Checksum $vswhereChecksum `
             -ExtractZip $False
             
    Get-Tool -ToolName "sentry-cli" `
            -Url $sentryCliDownload `
            -DestPath ($BuilderPaths.SupportRoot+'sentry-cli.exe') `
            -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "sentry-cli.exe") `
            -Checksum $sentryCliChecksum `
            -ExtractZip $False

    Get-Tool -ToolName "gettext" `
             -Url $gettextDownload `
             -DestPath ($BuilderPaths.SupportRoot+"$gettextFolderName/") `
             -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "$gettextFolderName.zip") `
             -Checksum $gettextChecksum `
             -ExtractZip $true

    Get-Tool -ToolName "s5cmd" `
             -Url $s5cmdDownload `
             -DestPath (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $s5cmdFolderName) `
             -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "s5cmd.zip") `
             -Checksum $s5cmdChecksum `
             -ExtractZip $true `
             -ZipRelocate $False `
             -ExtractInSupportRoot $False
    
    if( -not (Test-Path $azureSignToolPath ) ) {
        if (Get-Command "dotnet.exe" -ErrorAction SilentlyContinue) { 
            dotnet tool install AzureSignTool --version $azureSignToolVersion --tool-path $azureSignToolPath
        }
        else {
            Write-Warning "Missing dotnet executable to install azure sign tool"
        }
    }

    $7zaSource = Join-Path -Path $PSScriptRoot -ChildPath "\support\$7zaArchiveName"

    Expand-Tool -ToolName "7za" `
             -SourcePath $7zaSource `
             -DestPath (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath "$7zaFolderName/")

    Get-Tool -ToolName "Python Embedded (amd64)" `
             -Url $pythonEmbedAmd64Download `
             -DestPath (Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $pythonEmbedAmd64FolderName) `
             -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "python-embed-amd64.zip") `
             -Checksum $pythonEmbedAmd64Checksum `
             -ExtractZip $true `
             -ExtractInSupportRoot $False

    # Restore progress bar
    $ProgressPreference = 'Continue'
}

function Get-Vcpkg-Triplet {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$Arch
    )

    $triplet = "$Arch-windows"
    return $triplet;
}


function Get-Build-Name {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$Arch,
        [Parameter(Mandatory=$True)]
        [ValidateSet('Release', 'Debug')]
        [string]$BuildType
    )

    return "$Arch-windows-$BuildType";
}


function Build-Vcpkg {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [bool]$latest = $True
    )
    
    Set-MSVCEnvironment -Arch $arch -VersionMin $settings.VsVersionMin -VersionMax $settings.VsVersionMax
    
    $vcpkgPath = $settings["VcpkgPath"]
    if( $vcpkgPath -eq "" ) {
        Write-Host "No vcpkg path provided" -ForegroundColor DarkYellow

        $vcpkgPath = Join-Path -Path $PSScriptRoot -ChildPath vcpkg

        # for now, destroy the folder if it isnt configured on our side
        if( Test-Path $vcpkgPath ) {
            Remove-Item $vcpkgPath -Recurse -Force
        }

        Write-Host "Checking out vcpkg to $vcpkgPath" -ForegroundColor Yellow
        
        # if($buildConfig.vcpkg.manifest_mode) {
        #     git clone https://github.com/microsoft/vcpkg.git $vcpkgPath
        # } else {
        #     git clone https://gitlab.com/kicad/packaging/vcpkg.git $vcpkgPath
        # }
        git clone https://github.com/microsoft/vcpkg.git $vcpkgPath

        Set-Config -VcpkgPath $vcpkgPath 

        # get vcpkg alias updated
        Set-Aliases
    }

    # Bootstrap vcpkg
    Push-Location $vcpkgPath

    if( $latest ) {
        Write-Host "Updating vcpkg git repo" -ForegroundColor Yellow

        git fetch
        if($buildConfig.vcpkg.manifest_mode) {
            Write-Host "vcpkg.manifest_mode: start git reset --hard $vcpkgCommit"
            git checkout master
            git reset --hard $vcpkgCommit
        } else {
            git checkout kicad
            git reset --hard origin/kicad
        }
    }
    if ($buildConfig.vcpkg.manifest_mode) {
        # Manifest mode intentionally pins the vcpkg source tree to $vcpkgCommit.
        # Pulling after git reset --hard would fast-forward master and invalidate
        # binary-cache ABIs whenever upstream ports change.
        Write-Host "Keeping vcpkg at pinned commit $vcpkgCommit; skipping git pull"
    } else {
        Write-Host "Updating vcpkg kicad port branch"
        git pull
    }
    Write-Host "Using vcpkg commit: $(git rev-parse HEAD)"
    .\bootstrap-vcpkg.bat
    Set-Aliases
    & vcpkg upgrade
    & vcpkg update
    

    if(-Not $buildConfig.vcpkg.manifest_mode) {
        # Setup dependencies
        $triplet = Get-Vcpkg-Triplet -Arch $arch

        $dependencies = @()
        $dependencies = $dependencies + $buildConfig.vcpkg.dependencies

        # Format the dependencies with the triplet
        for ($i = 0; $i -lt $dependencies.Count; $i++) {
            $dependencies[$i] = $dependencies[$i]+":$triplet"
        }

        vcpkg install $dependencies --recurse 2>&1

        if ($LastExitCode -ne 0) {
            Write-Error "Failure installing vcpkg ports"
            Exit [ExitCodes]::VcpkgInstallPortsFailure
        } else {
            Write-Host "vcpkg ports installed/updated" -ForegroundColor Green
        }

        # Unforunately, theres no "install or upgrade" command
        # We can safely however run ugprade and install and it'll just do nothing in the worse case
        vcpkg upgrade $dependencies --no-dry-run 2>&1

        if ($LastExitCode -ne 0) {
            Write-Error "Failure upgrading vcpkg ports"
            Exit [ExitCodes]::VcpkgInstallPortsFailure
        } else {
            Write-Host "vcpkg ports installed/updated" -ForegroundColor Green
        }
    }

    Pop-Location
}

function Get-KiCad-CommitHash {

    Push-Location (Get-Source-Path kicad)

    $commitHash = (git rev-parse --verify HEAD)

    Pop-Location

    return $commitHash
}

function Get-KiCad-PackageVersion {

    if( $buildConfig.train -eq "stable" )
    {
        return $buildConfig.package_version
    }
    else
    {
        Push-Location (Get-Source-Path kicad)
    
        $revCount = (git describe --long --tags | %{$_ -replace "-","."} )
    
        Pop-Location
    
        return "$revCount"
    }
}

function Get-KiCad-Version {
    $srcFile = Join-Path -Path (Get-Source-Path kicad) -ChildPath "CMakeModules\KiCadVersion.cmake"
    if( -not (Test-Path $srcFile ) )
    {
        # new path in master
        $srcFile = Join-Path -Path (Get-Source-Path kicad) -ChildPath "cmake\KiCadVersion.cmake"
    }


    $result = Select-String -Path $srcFile -Pattern '(?<=KICAD_SEMANTIC_VERSION\s")([0-9]+).([0-9])+' -AllMatches | % { $_.Matches } | % { $_.Value } | Select-Object -First 1

    return $result
}

function Get-KiCad-PackageVersion-Msix {

    $base = Get-KiCad-Version
    
    Push-Location (Get-Source-Path kicad)
    $revCount = (git describe --long --tags | %{$_ -replace "-","."} )
    Pop-Location

    # SPECIAL REQUIREMENT
    # MSIX package version must always end with .0
    return "${base}.${revCount}.0"
}


function Sign-File {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [string]$File
    )

    Write-Host "Signing file: $File" -ForegroundColor Blue

    if( $SignAKV ) {
        azuresigntool sign -kvt "$AKVTenantId" -fd sha256 `
                            -td sha256 -kvu "$AKVUrl" -kvi "$AKVAppId" `
                            -kvs "$AKVAppSecret" -kvc "$AKVCertName" `
                            --skip-signed `
                            -tr http://timestamp.digicert.com -q "$File"
                        
        if ($LastExitCode -ne 0) {
            Write-Error "Error signing file $File, exit code $LastExitCode"
            Exit [ExitCodes]::SignFail
        }
    } 
    else {
        signtool.exe sign /a /n "$($settings.SignSubjectName)" /fd sha256 /tr http://timestamp.sectigo.com /td sha256 /q $File
    
        if ($LastExitCode -ne 0) {
            Write-Error "Error signing file $File, exit code $LastExitCode"
            Exit [ExitCodes]::SignFail
        }
    }
}


# HQ DFM plugin (kicad-hqdfm-plugin): pinned release asset, bundled as zip into hqplugins.
# Version + SHA-256 live in build-configs (kicad-hq.json -> sources.dfm*);
# the asset name is fixed by the upstream release layout.
$dfmPluginVersion = (Get-Source-Ref -sourceKey "dfm")
$dfmPluginAsset = "HQ_DFM_kicad_plugin.zip"
$dfmDownload = "https://github.com/Huaqiu-Electronics/kicad-hqdfm-plugin/releases/download/$dfmPluginVersion/$dfmPluginAsset"
$dfmChecksum = (Get-Source-Ref -sourceKey "dfm-sha256")

# edge-headless (HQ Edge runtime): pinned release artifact, bundled beside kicad.exe.
# Version + SHA-256 live in build-configs (kicad-hq.json -> sources.edge-headless*);
# the asset name is fixed by the upstream release layout.
$edgeHeadlessVersion = (Get-Source-Ref -sourceKey "edge-headless")
$edgeHeadlessAsset = "edge-headless-win-x64.zip"
$edgeHeadlessDownload = "https://github.com/Huaqiu-Electronics/edge-headless/releases/download/$edgeHeadlessVersion/$edgeHeadlessAsset"
$edgeHeadlessChecksum = (Get-Source-Ref -sourceKey "edge-headless-sha256")

# freerouting (HQ Freerouting integration): pinned release artifact, placed
# directly in the kicad bin directory beside kicad.exe.
# Version + SHA-256 live in build-configs (kicad-hq.json -> sources.freerouting*);
# the asset name is fixed by the upstream release layout.
$freeroutingVersion = (Get-Source-Ref -sourceKey "freerouting")
$freeroutingAsset = "freerouting.exe"
$freeroutingDownload = "https://github.com/Huaqiu-Electronics/dsh-tool-freerouting/releases/download/$freeroutingVersion/$freeroutingAsset"
$freeroutingChecksum = (Get-Source-Ref -sourceKey "freerouting-sha256")

$mcpClientRef = (Get-Source-Ref -sourceKey "kicad-mcp-client")
$mcpClientBranch = $mcpClientRef -replace "branch/", ""
$mcpClientDownload = "https://github.com/Huaqiu-Electronics/kicad-mcp-client/archive/refs/heads/$mcpClientBranch.zip"

$mcpServerRef = (Get-Source-Ref -sourceKey "kicad-mcp")
$mcpServerBranch = $mcpServerRef -replace "branch/", ""
$mcpServerDownload = "https://github.com/Huaqiu-Electronics/kicad-mcp/archive/refs/heads/$mcpServerBranch.zip"

function Start-Prepare-Package {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = "Release",
        [Parameter(Mandatory=$False)]
        [bool]$includeVcpkgDebugSymbols = $False,
        [Parameter(Mandatory=$False)]
        [bool]$lite = $False,
        [Parameter(Mandatory=$False)]
        [bool]$sign = $False,
        [Parameter(Mandatory=$False)]
        [bool]$sentryArtifact = $false,
        [Parameter(Mandatory=$False)]
        [bool]$portable = $False
    )
    # Required for signing
    Set-MSVCEnvironment -Arch $arch -VersionMin $settings.VsVersionMin -VersionMax $settings.VsVersionMax

    # Save commit hash to a file
    $commitHashPath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath "commit-hash"
    Get-KiCad-CommitHash | Out-File -FilePath $commitHashPath -Encoding ascii

    $packageVersion = Get-KiCad-PackageVersion
    $kicadVersion = Get-KiCad-Version

    $nsisArch = Get-NSISArch -Arch $arch

    Write-Host "Package Version: $packageVersion"
    Write-Host "KiCad Version: $kicadVersion"
    if($lite) {
        Write-Host "Lite package"
    }
    elseif($portable) {
        Write-Host "Portable package"
    }
    else {
        Write-Host "Full package"
    }

    $triplet = Get-Vcpkg-Triplet -Arch $arch
    $buildName = Get-Build-Name -Arch $arch -BuildType $buildType

    if($buildConfig.vcpkg.manifest_mode) {
        $kiPath = Get-Source-Path kicad
        $vcpkgInstalledRoot = Join-Path -Path $kiPath -ChildPath "build/$buildName/vcpkg_installed/$triplet/"
    } else {
        $vcpkgInstalledRoot = Join-Path -Path $settings["VcpkgPath"] -ChildPath "installed\$triplet\"
    }
    $vcpkgInstalledRootPrimary = $vcpkgInstalledRoot
    $destRoot = Join-Path -Path $PSScriptRoot -ChildPath ".out\$buildName\"
    $destBin = Join-Path -Path $destRoot -ChildPath "bin\"
    $destLib = Join-Path -Path $destRoot -ChildPath "lib\"
    $destShare = Join-Path -Path $destRoot -ChildPath "share\"
    $destEtc = Join-Path -Path $destRoot -ChildPath "etc\"

    # Now delete the existing output content
    if( Test-Path $destRoot )
    {
        Remove-Item $destRoot -Recurse -Force
    }

    Install-Kicad -arch $arch -buildType $buildType

    # lite 包不带 python，跳过 kicad-mcp-client / kicad-mcp
    if( -not $lite )
    {
        # kicad-mcp-client
        $mcpClientRef = Get-Source-Ref -sourceKey "kicad-mcp-client"
        if (-not $mcpClientRef) { $mcpClientRef = "branch/main" }

        $mcpClientDest = Join-Path -Path $destBin -ChildPath "kicad-mcp-client"
        Get-Source -url "https://github.com/Huaqiu-Electronics/kicad-mcp-client" `
                   -dest $mcpClientDest `
                   -sourceType git `
                   -latest $True `
                   -ref $mcpClientRef

        if( Test-Path (Join-Path $mcpClientDest ".git") ) {
            Remove-Item (Join-Path $mcpClientDest ".git") -Recurse -Force
        }

        # kicad-mcp
        # NOTE: we'd ship the uv.lock file so that cn users can install from the mirror of the deps , while uvx kicad-mcp will not apply to the uv.lock file
        $mcpServerRef = Get-Source-Ref -sourceKey "kicad-mcp"
        if (-not $mcpServerRef) { $mcpServerRef = "branch/main" }

        $mcpServerDest = Join-Path -Path $destBin -ChildPath "kicad-mcp"
        Get-Source -url "https://github.com/Huaqiu-Electronics/kicad-mcp" `
                   -dest $mcpServerDest `
                   -sourceType git `
                   -latest $True `
                   -ref $mcpServerRef

        if( Test-Path (Join-Path $mcpServerDest ".git") ) {
            Remove-Item (Join-Path $mcpServerDest ".git") -Recurse -Force
        }
    }

    $desthqPlugin = Join-Path -Path $destShare -ChildPath "kicad\resources\hqplugins\"

    Write-Host "desthqPlugin: $desthqPlugin"

    if( -not (Test-Path $desthqPlugin ) )
    {
        Write-Host "Destination directory $desthqPlugin does not exist. Creating it..."
        New-Item -ItemType "directory" -Path $desthqPlugin -Force
    }

    Get-Tool -ToolName "DFM" `
             -Url $dfmDownload `
             -DestPath (Join-Path -Path $desthqPlugin -ChildPath $dfmPluginAsset) `
             -DownloadPath (Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath $dfmPluginAsset) `
             -Checksum $dfmChecksum `
             -ExtractZip $False `
             -ExtractInSupportRoot $False


    # -------------------------------------------------------------------------
    # Install Bun (Flattened)
    # -------------------------------------------------------------------------
    $bunVersion = "1.3.5"
    $bunZip = "bun-windows-x64.zip"
    $bunUrl = "https://github.com/oven-sh/bun/releases/download/bun-v$bunVersion/$bunZip"
    $bunDownloadPath = Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath $bunZip

    # Use Get-Tool to handle download (DestPath set to download path means just download)
    Get-Tool -ToolName "Bun" `
             -Url $bunUrl `
             -DestPath $bunDownloadPath `
             -DownloadPath $bunDownloadPath `
             -ExtractZip $False

    Write-Host "Extracting and flattening Bun to $destBin"
    $bunTempDir = Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "bun-temp"
    if (Test-Path $bunTempDir) { Remove-Item $bunTempDir -Recurse -Force }
    
    # Extract using 7za
    & 7za x $bunDownloadPath -o"$bunTempDir" -y > $null

    # Flatten copy
    Get-ChildItem -Path $bunTempDir -Recurse -File | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination $destBin -Force
    }
    Remove-Item $bunTempDir -Recurse -Force
    Write-Host "Bun installed successfully" -ForegroundColor Green

    # lite 包不带 python，跳过 uv
    if( -not $lite )
    {
        # -------------------------------------------------------------------------
        # Install uv (Flattened)
        # -------------------------------------------------------------------------
        $uvVersion = "0.9.18"
        $uvZip = "uv-x86_64-pc-windows-msvc.zip"
        $uvUrl = "https://github.com/astral-sh/uv/releases/download/$uvVersion/$uvZip"
        $uvDownloadPath = Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath $uvZip

        # Use Get-Tool to handle download
        Get-Tool -ToolName "uv" `
                 -Url $uvUrl `
                 -DestPath $uvDownloadPath `
                 -DownloadPath $uvDownloadPath `
                 -ExtractZip $False

        Write-Host "Extracting and flattening uv to $destBin"
        $uvTempDir = Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "uv-temp"
        if (Test-Path $uvTempDir) { Remove-Item $uvTempDir -Recurse -Force }

        # Extract using 7za
        & 7za x $uvDownloadPath -o"$uvTempDir" -y > $null

        # Flatten copy
        Get-ChildItem -Path $uvTempDir -Recurse -File | ForEach-Object {
            Copy-Item -Path $_.FullName -Destination $destBin -Force
        }
        Remove-Item $uvTempDir -Recurse -Force
        Write-Host "uv installed successfully" -ForegroundColor Green
    }
    # -------------------------------------------------------------------------

    # -------------------------------------------------------------------------
    # Install edge-headless (HQ Edge runtime) beside kicad.exe
    # -------------------------------------------------------------------------
    if( -not $lite )
    {
        # The HQ_EDGE_LAUNCHER resolves edge-headless relative to the kicad.exe
        # directory, so the staged layout must be exactly:
        #   <kicad.exe dir>\edge-headless\bin\node.exe
        #   <kicad.exe dir>\edge-headless\bin\hq-edge-server.cjs
        #   <kicad.exe dir>\edge-headless\bin\dsh.cmd
        Write-Host "Installing edge-headless $edgeHeadlessVersion..." -ForegroundColor Yellow

        $edgeHeadlessZipPath = Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath $edgeHeadlessAsset

        Get-Tool -ToolName "edge-headless" `
                 -Url $edgeHeadlessDownload `
                 -DestPath $edgeHeadlessZipPath `
                 -DownloadPath $edgeHeadlessZipPath `
                 -Checksum $edgeHeadlessChecksum `
                 -ExtractZip $False

        $edgeHeadlessTempDir = Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath "edge-headless-temp"
        if (Test-Path $edgeHeadlessTempDir) { Remove-Item $edgeHeadlessTempDir -Recurse -Force }

        # Extract using 7za (same path as bun/uv above)
        & 7za x $edgeHeadlessZipPath -o"$edgeHeadlessTempDir" -y > $null
        if ($LastExitCode -ne 0) {
            Write-Error "Failed to extract edge-headless"
            Exit [ExitCodes]::ExtractionFailure
        }

        # The release ZIP root contains a single `edge-headless/` folder
        $edgeHeadlessZipRoot = Join-Path -Path $edgeHeadlessTempDir -ChildPath "edge-headless"
        if( -not (Test-Path $edgeHeadlessZipRoot) ) {
            Write-Error "edge-headless ZIP does not contain the expected edge-headless/ root folder"
            Exit [ExitCodes]::ExtractionFailure
        }

        # Drop the DSH per-user profile cache (dsh/.dsh). The upstream release asset
        # bundles a machine-specific profile: tens of thousands of node_modules
        # files with >260-char paths (which NSIS cannot package under the stage
        # root) plus a .credentials.yaml. It is recreated by the CLI on first use
        # and must never be shipped to end users. (Targeted path, no recursive
        # scan: the tree itself contains >260-char paths.)
        $edgeHeadlessDshCache = Join-Path -Path $edgeHeadlessZipRoot -ChildPath "dsh\.dsh"
        if( Test-Path $edgeHeadlessDshCache ) {
            Write-Host "Removing edge-headless per-user cache: $edgeHeadlessDshCache"
            try {
                Remove-Item $edgeHeadlessDshCache -Recurse -Force -ErrorAction Stop
            } catch {
                # Some files inside the cache exceed MAX_PATH; bypass the length
                # limit via the extended-path prefix (works with or without the
                # LongPathsEnabled OS policy).
                [System.IO.Directory]::Delete("\\?\" + $edgeHeadlessDshCache, $true)
            }
        }

        $edgeHeadlessDest = Join-Path -Path $destBin -ChildPath "edge-headless"
        if( Test-Path $edgeHeadlessDest ) { Remove-Item $edgeHeadlessDest -Recurse -Force }
        Move-Item -Path $edgeHeadlessZipRoot -Destination $edgeHeadlessDest
        Remove-Item $edgeHeadlessTempDir -Recurse -Force

        # Integrity gate: never ship a partially extracted runtime
        foreach( $edgeHeadlessRequiredFile in @("bin\node.exe", "bin\hq-edge-server.cjs", "bin\dsh.cmd") ) {
            if( -not (Test-Path (Join-Path $edgeHeadlessDest $edgeHeadlessRequiredFile)) ) {
                Write-Error "edge-headless staging is missing expected file: $edgeHeadlessRequiredFile"
                Exit [ExitCodes]::ExtractionFailure
            }
        }

        Write-Host "edge-headless $edgeHeadlessVersion installed successfully" -ForegroundColor Green
    }
    # -------------------------------------------------------------------------

    # -------------------------------------------------------------------------
    # Install freerouting (HQ Freerouting integration) beside kicad.exe
    # -------------------------------------------------------------------------
    # The standalone freerouting.exe is placed directly in the kicad bin
    # directory (e.g. ...\bin\freerouting.exe), next to kicad.exe and
    # edge-headless, matching the expected layout
    # C:\code\kicad-hq-dev\build\out\bin\freerouting.exe after install.
    Write-Host "Installing freerouting $freeroutingVersion..." -ForegroundColor Yellow

    $freeroutingDownloadPath = Join-Path -Path $BuilderPaths.DownloadsRoot -ChildPath $freeroutingAsset
    $freeroutingDest = Join-Path -Path $destBin -ChildPath $freeroutingAsset

    Get-Tool -ToolName "freerouting" `
             -Url $freeroutingDownload `
             -DestPath $freeroutingDest `
             -DownloadPath $freeroutingDownloadPath `
             -Checksum $freeroutingChecksum `
             -ExtractZip $False

    # Integrity gate: never ship a partially downloaded tool
    if( -not (Test-Path $freeroutingDest) ) {
        Write-Error "freerouting staging is missing expected file: $freeroutingDest"
        Exit [ExitCodes]::ExtractionFailure
    }

    Write-Host "freerouting $freeroutingVersion installed successfully" -ForegroundColor Green
    # -------------------------------------------------------------------------


    # Perfect time to create the sentry artifact
    if( $sentryArtifact ) {
        $outFileName = "$($buildConfig.output_prefix)$packageVersion-$nsisArch-sentry.zip"

        $sentryOutPath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath $outFileName

        7za a -tzip -mm=lzma -bsp0 $sentryOutPath -x!*\ ($destBin+"\*") -r0

                
        # Now create source bundles for sentry
        $srcBundleArchiveFileName = "$($buildConfig.output_prefix)$packageVersion-$nsisArch-sentry-src.zip"

        $sentrySrcOutPath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath $srcBundleArchiveFileName
        
        $pdbsFolder = Join-Path -Path $PSScriptRoot -ChildPath ".out\$buildName-pdb\"
        $bundleOutFolder = Join-Path -Path $PSScriptRoot -ChildPath ".out\$buildName-sentry-src\"
        
        $files = Get-ChildItem -Path $pdbsFolder -Filter *.pdb
        foreach ($file in $files) {
            sentry-cli difutil bundle-sources $file.FullName -o $bundleOutFolder
        }
        
        7za a -tzip -mm=lzma -bsp0 $sentrySrcOutPath -x!*\ ($bundleOutFolder+"\*") -r0
    }

    if( $buildType -eq 'Debug' )
    {
        $vcpkgInstalledRoot = Join-Path -Path $vcpkgInstalledRoot -ChildPath "debug"
    }

    
    if($buildConfig.vcpkg.manifest_mode) {
        $vcpkgInstalledBin = Join-Path -Path $vcpkgInstalledRoot -ChildPath "bin\"

        Write-Host "Copying from $vcpkgInstalledBin to $destBin" -ForegroundColor Yellow
        Copy-Item "$vcpkgInstalledBin*" -Destination $destBin -Filter *.dll -Recurse
    } else {
        # All libraries to copy _should use a wildcard at the end
        # This is to copy both the .dll and .pdb
        # Or only .dll based on switch
        $vcpkgBinCopy = @()
        $vcpkgBinCopy = $vcpkgBinCopy + $buildConfig.vcpkg.package_globs
    
        $vcpkgInstalledBin = Join-Path -Path $vcpkgInstalledRoot -ChildPath "bin\"
    
        Write-Host "Copying from $vcpkgInstalledBin to $destBin" -ForegroundColor Yellow
        foreach( $copyFilter in $vcpkgBinCopy )
        {
            $source = "$vcpkgInstalledBin\$copyFilter"
    
            if(!$includeVcpkgDebugSymbols)
            {
                $source += ".dll";
            }
    
            Write-Host "Copying $source"
            Copy-Item $source -Destination $destBin -Recurse
        }
    }

    ## etc
    ## For now the etc folder should be harmless to copy over entirely
    $srcEtc = Join-Path -Path $vcpkgInstalledRoot -ChildPath "etc\"
    Copy-Item $srcEtc -Destination $destEtc -Recurse -Container  -Force

    ## ngspice related
    $ngspiceLib = Join-Path -Path $vcpkgInstalledRoot -ChildPath "lib\ngspice"
    $ngspiceDestLib = Join-Path -Path $destLib -ChildPath "ngspice\"
    Write-Host "Copying ngspice lib $ngspiceLib to $destLib"
    Copy-Item $ngspiceLib -Destination $ngspiceDestLib -Recurse -Container -Force

    #wx locale
    $vcpkgLocaleShare = Join-Path -Path $vcpkgInstalledRoot -ChildPath "share\locale"
    $destLocaleShare = Join-Path -Path $destShare -ChildPath "locale\"
    Write-Host "Copying share locale $vcpkgLocaleShare to $destLocaleShare"
    Copy-Item $vcpkgLocaleShare -Destination $destLocaleShare -Recurse -Container -Force

    ### fixup for 64-bit....ngspice appends "64" to the end of the code model names wrongly
    if( $arch -eq [Arch]::x64 )
    {
        Get-ChildItem $ngspiceDestLib -Filter *64.cm |
        Foreach-Object {
            $newName = $_.Name -replace '64.cm','.cm'

            Rename-Item -Path $_.FullName -NewName $newName
        }
    }

    ## now python3
    $python3Source = "$vcpkgInstalledRootPrimary\tools\python3\*"
    Write-Host "Copying python3 $python3Source to $destBin"
    Copy-Item $python3Source -Destination $destBin -Recurse -Force

    ### but delete the scripts folder as this stuff is mostly host based paths
    ### We will create these later
    Remove-Item (Join-Path -Path $destBin -ChildPath "\Scripts\") -Recurse -ErrorAction SilentlyContinue

    if( $lite )
    {
        # lite 包精简 Python：KiCad 启动时仍会初始化解释器，必须保留
        # python3*.dll、DLLs 与 Lib，这里只去掉解释器可执行文件、站点包和用不到的 stdlib
        Write-Host "Trimming python runtime for lite package" -ForegroundColor Cyan

        foreach( $pythonExe in @("python.exe", "pythonw.exe", "_freeze_module.exe", "venvlauncher.exe", "venvwlauncher.exe") ) {
            Remove-Item (Join-Path -Path $destBin -ChildPath $pythonExe) -Force -ErrorAction SilentlyContinue
        }

        foreach( $pythonDir in @("Lib\site-packages", "Lib\test", "Lib\idlelib", "Lib\turtledemo", "Lib\ensurepip", "Lib\lib2to3", "Lib\msilib", "Lib\venv", "Lib\pydoc_data") ) {
            Remove-Item (Join-Path -Path $destBin -ChildPath $pythonDir) -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
    else
    {
        $siteCustomizeSource = Join-Path -Path $PSScriptRoot -ChildPath "\support\sitecustomize.py"
        $siteCustomizeDest = Join-Path -Path $destBin -ChildPath "Lib/site-packages"
        Copy-Item $siteCustomizeSource -Destination $siteCustomizeDest -Force

        $kicadCmdSource = Join-Path -Path $PSScriptRoot -ChildPath "\support\kicad-cmd.bat"
        Copy-Item $kicadCmdSource -Destination $destBin -Force

        ### lets setup pip
        $hostArch = Get-HostArch
        if( $arch -eq $hostArch ) {
            # we can't run this if the python.exe compiled isn't the same arch
            Write-Host "Ensuring pip is bundled and installed"
            $pythonBin = Join-Path -Path $destBin -ChildPath "python.exe"
            & $pythonBin -m ensurepip --upgrade
            if ($LastExitCode -ne 0) {
                Write-Error "Error ensuring pip"
                Exit [ExitCodes]::EnsurePip
            }
        }

        if( $arch -ne [Arch]::arm64) {
            # no wxpython on arm64 due to reqs not existing for the arch
            $wxRequirements = Join-Path -Path $PSScriptRoot -ChildPath "\support\wxrequirements.txt"

            Write-Host "Making sure the wxPython requirements are included"
            & $pythonBin -m pip install -r $wxRequirements
            if ($LastExitCode -ne 0) {
                Write-Error "Error installing wxpython requirements"
                Exit [ExitCodes]::WxPythonRequirements
            }

            $extraRequirements = Join-Path -Path $PSScriptRoot -ChildPath "\support\extrarequirements.txt"

            Write-Host "Making sure the wxPython requirements are included"
            & $pythonBin -m pip install -r $extraRequirements
            if ($LastExitCode -ne 0) {
                Write-Error "Error installing extra requirements"
                Exit [ExitCodes]::ExtraRequirements
            }
        }

        ### patch python manifest
        Patch-Python-Manifest -PythonRoot $destBin
    }

    ## now libxslt
    $xsltprocSource = "$vcpkgInstalledRootPrimary\tools\libxslt\xsltproc.exe"
    if( Test-Path -Path $xsltprocSource ) {
        Write-Host "Copying $xsltprocSource to $destBin"
        Copy-Item $xsltprocSource -Destination $destBin -Recurse  -Force
    }

    if( -not $lite )
    {
        # Add the prep bin folder to PATH so kicad-cli is available for library builds
        $env:Path = $destBin + ";" + $env:Path
        $originalEnvPath = $env:Path

        # we need this for packing scripts to work
        $env:PYTHONUTF8=1

        # When cross-compiling, the target Python in destBin cannot run on the host.
        # Use the host-arch Python embedded package downloaded during init instead.
        $hostArch = Get-HostArch
        $hostPython3Path = $null
        if( $hostArch -ne $arch ) {
            $hostPython3Path = Join-Path -Path $BuilderPaths.SupportRoot -ChildPath $pythonEmbedAmd64FolderName
            Write-Host "Cross-compiling for ${arch}: using $hostArch embedded Python from $hostPython3Path for kicad-symbols cmake configure and install" -ForegroundColor Yellow
            $env:Path = $hostPython3Path + ";" + $env:Path
        }

        # we "build" libraries here as we need a functioning kicad-cli
        if (-not $portable) {
            Build-Library-Source -arch $arch -buildType $buildType -libraryFolderName kicad-symbols
            $env:Path = $originalEnvPath

            Build-Library-Source -arch $arch -buildType $buildType -libraryFolderName kicad-footprints
            Build-Library-Source -arch $arch -buildType $buildType -libraryFolderName kicad-packages3D
            Build-Library-Source -arch $arch -buildType $buildType -libraryFolderName kicad-templates
        }

        if( $hostPython3Path )
        {
            $env:Path = $hostPython3Path + ";" + $env:Path
        }

        if (-not $portable) {
            Install-Library -arch $arch -buildType $buildType -libraryFolderName kicad-symbols
            $env:Path = $originalEnvPath

            Install-Library -arch $arch -buildType $buildType -libraryFolderName kicad-footprints
            Install-Library -arch $arch -buildType $buildType -libraryFolderName kicad-packages3D
            Install-Library -arch $arch -buildType $buildType -libraryFolderName kicad-templates
        }

        # unset this so we dont find something weird out later
        $env:PYTHONUTF8=$null
    }

    if( $sign ) {
        Get-ChildItem $destBin -Recurse -Filter *.exe |
        Foreach-Object {
            Sign-File -File $_.FullName
        }
        
        Get-ChildItem $destBin -Recurse -Filter *.dll |
        Foreach-Object {
            Sign-File -File $_.FullName
        }
        
        Get-ChildItem $destBin -Recurse -Filter *.kiface |
        Foreach-Object {
            Sign-File -File $_.FullName
        }
        
        # python
        Get-ChildItem $destBin -Recurse -Filter *.pyd |
        Foreach-Object {
            Sign-File -File $_.FullName
        }
        
        # ngspice
        Get-ChildItem $ngspiceDestLib -Recurse -Filter *.cm |
        Foreach-Object {
            Sign-File -File $_.FullName
        }
    }

    Write-Host "Package prep complete" -ForegroundColor Green
}

function script:Patch-Python-Manifest([string]$PythonRoot) {
    $pythonManifest = Join-Path -Path $PSScriptRoot -ChildPath "\support\python.manifest"

    & mt.exe -nologo -manifest $pythonManifest -outputresource:"$PythonRoot\python.exe;#1"
    if ($LastExitCode -ne 0) {
        Write-Error "Error patching python manifest"
        Exit [ExitCodes]::PythonManifestPatchFailure
    }
}

function Start-Package-Nsis {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = "Release",
        [Parameter(Mandatory=$False)]
        [bool]$includeVcpkgDebugSymbols = $False,
        [Parameter(Mandatory=$False)]
        [bool]$lite = $False,
        [Parameter(Mandatory=$False)]
        [bool]$postCleanup = $False,
        [Parameter(Mandatory=$False)]
        [bool]$sign = $False
    )

    $packageVersion = Get-KiCad-PackageVersion
    $kicadVersion = Get-KiCad-Version
    
    # needed to copy vcredist
    Set-MSVCEnvironment -Arch $arch -VersionMin $settings.VsVersionMin -VersionMax $settings.VsVersionMax

    $nsisArch = Get-NSISArch -Arch $arch

    Write-Host "Package Version: $packageVersion"
    Write-Host "KiCad Version: $kicadVersion"
    if($lite) {
        Write-Host "Lite package"
    }
    else {
        Write-Host "Full package"
    }

    $buildName = Get-Build-Name -Arch $arch -BuildType $buildType

    $destRoot = Join-Path -Path $PSScriptRoot -ChildPath ".out\$buildName\"

    ## now nsis
    $nsisSource = Join-Path -Path $PSScriptRoot -ChildPath "nsis\"
    Write-Host "Copying nsis $nsisSource to $destRoot"
    Copy-Item $nsisSource -Destination $destRoot -Recurse -Container -Force

    ## copy redist over to nsis folder from MSVC itself
    # $vcredistDest = Join-Path -Path $destRoot -ChildPath "nsis\vcredist\"
    # if( -not (Test-Path $vcredistDest) ) {
    #     New-Item -Path $vcredistDest -ItemType "directory"
    # }
    # Copy-Item -Path "$env:VCToolsRedistDir\*" -Destination $vcredistDest -Include vc_redist*

    if ($env:VCToolsRedistDir -eq $null) {
        # XXX: Hack to work around this issue: https://github.com/actions/runner-images/issues/10819
        $env:VCToolsRedistDir = -join ($env:VCINSTALLDIR, "Redist\MSVC\", $env:VCToolsVersion, "\")
    }

    $destRoot = Join-Path -Path $PSScriptRoot -ChildPath ".out\$buildName\"
    $destBin = Join-Path -Path $destRoot -ChildPath "bin\"    

    Copy-Item $env:VCToolsRedistDir\x64\Microsoft.VC143.CRT\*.dll  -Destination $destBin

    ## HACKFIX
    ## Last minute commit to 9.0 introduced path limit breaking file
    $badFile = Join-Path -Path $destRoot -ChildPath "share\kicad\demos\kit-dev-coldfire-xilinx_5213\kit-dev-coldfire.pretty\DSUB-9_Female_Horizontal_P2.77x2.84mm_EdgePinOffset7.70mm_Housed_MountingHolesOffset9.12mm.kicad_mod"
    if( Test-Path -Path $badFile )
    {
        Remove-Item -Path $badFile
    }

    ## HACKFIX
    ## makensis (NSIS) cannot open files whose absolute path exceeds its internal
    ## path buffer (~250 chars), even below the 260 MAX_PATH limit. The staged
    ## edge-headless runtime ships node_modules with very long DevTools doc
    ## filenames (e.g. dsh-experimental-inspector/.../descriptions/*.md). 7-Zip
    ## (used by the portable package) tolerates them; makensis aborts on the first
    ## one (observed: "File: failed opening file ... -- aborting creation process").
    ## Prune any such file from the staged output so the installer build succeeds.
    ## $file.FullName is exactly the absolute path makensis will try to open.
    ## Walking $destRoot (not just bin) also guards lib/etc/share against future
    ## over-long files. Only the full-installer path runs this; portable (7-Zip)
    ## is unaffected.
    $nsisTooLongFiles = Get-ChildItem -Path $destRoot -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName.Length -gt 240 }
    foreach( $nsisBadFile in $nsisTooLongFiles ) {
        Write-Host ("Removing NSIS-incompatible over-long path ({0} chars): {1}" -f $nsisBadFile.FullName.Length, $nsisBadFile.FullName)
        Remove-Item -LiteralPath $nsisBadFile.FullName -Force
    }


    ## Run NSIS
    $nsisScript = Join-Path -Path $destRoot -ChildPath "nsis\$($buildConfig.nsis.file)"

    Write-Host "Copying LICENSE.README as copyright.txt"

    $readmeSrc = Join-Path -Path (Get-Source-Path kicad) -ChildPath "LICENSE.README"
    Copy-Item $readmeSrc -Destination "$destRoot\COPYRIGHT.txt" -Force

    $outTags = ""
    if( $buildType -eq 'Debug' )
    {
        $outTags = '-dbg'
    }

    if( $lite ) {
        $outTags = "$outTags-lite"
    }

    $outFileName = "$($buildConfig.output_prefix)$packageVersion-$nsisArch$outTags.exe"
    
    $destKicadShare = Join-Path -Path $destRoot -ChildPath "share\kicad"

    if( $lite )
    {
        # needed for lite mode to enable footprints and symbols, why? who knows for now
        New-Item -ItemType "directory" -Path (Join-Path -Path $destKicadShare -ChildPath "\footprints")
        New-Item -ItemType "directory" -Path (Join-Path -Path $destKicadShare -ChildPath "\symbols")
        
        $libRefName = "master";
        # out of laziness we will just use the symbol ref as the ref for all libraries download in the lite
        if( $buildConfig.sources.symbols.ref ) {
            if( $buildConfig.sources.symbols.ref.StartsWith("branch/") ) {
                $libRefName = $buildConfig.sources.symbols.ref.Replace("branch/", "")
            }
            elseif ( $buildConfig.sources.symbols.ref.StartsWith("tag/") ) {
                $libRefName = $buildConfig.sources.symbols.ref.Replace("tag/", "")
            }
        }

        makensis /DPACKAGE_VERSION=$packageVersion `
            /DKICAD_VERSION=$kicadVersion `
            /DOUTFILE="..\..\$outFileName" `
            /DARCH="$nsisArch" `
            /DLIBRARIES_TAG="$libRefName" `
            /DMSVC `
            "$nsisScript"
    }
    else
    {
        makensis /DPACKAGE_VERSION=$packageVersion `
            /DKICAD_VERSION=$kicadVersion `
            /DOUTFILE="..\..\$outFileName" `
            /DARCH="$nsisArch" `
            /DMSVC `
            "$nsisScript"
    }

    if($postCleanup) {
        $nsisFolder = Join-Path -Path $destRoot -ChildPath "nsis"
        Remove-Item $nsisFolder -Recurse -Force
    }


    if ($LastExitCode -ne 0) {
        Write-Error "Error building nsis package"
        Exit [ExitCodes]::NsisFailure
    }

}

function Start-Package-Pdb() {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = "Release"
    )
    
    $triplet = Get-Vcpkg-Triplet -Arch $arch
    $buildName = Get-Build-Name -Arch $arch -BuildType $buildType
    $sourceFolder = Join-Path -Path $PSScriptRoot -ChildPath ".out\$buildName-pdb\"
    
    $sourceFolder = Join-Path -Path $PSScriptRoot -ChildPath ".out\$buildName-pdb\"

    $packageVersion = Get-KiCad-PackageVersion
    $kicadVersion = Get-KiCad-Version

    $nsisArch = Get-NSISArch -Arch $arch
    $programPdbOutFileName = "$($buildConfig.output_prefix)$packageVersion-$nsisArch-pdbs.zip"

    $programPdbOutPath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath $programPdbOutFileName

    7za a -tzip -mm=lzma -bsp0 $programPdbOutPath $sourceFolder
    
    if ($LastExitCode -ne 0) {
        Write-Error "Error packaging PDBs"
        Exit [ExitCodes]::PdbPackageFail
    }

    $vcpkgPdbSource = Join-Path -Path (Get-Source-Path kicad) -ChildPath "build/$buildName/vcpkg_installed/$triplet/"
    if($buildType -eq 'Release') {
        $vcpkgPdbSource = Join-Path -Path $vcpkgPdbSource -ChildPath "bin";
    } else {
        $vcpkgPdbSource = Join-Path -Path $vcpkgPdbSource -ChildPath "debug/bin";
    }

    $vcpkgPdbOutFileName = "$($buildConfig.output_prefix)$packageVersion-$nsisArch-vcpkg-pdbs.zip"
    $vcpkgPdbOutPath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath $vcpkgPdbOutFileName

    7za a -tzip -mm=lzma -bsp0 $vcpkgPdbOutPath $vcpkgPdbSource
    
    if ($LastExitCode -ne 0) {
        Write-Error "Error packaging vcpkg PDBs"
        Exit [ExitCodes]::PdbPackageFail
    }

}

function Start-Package-Portable {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = "Release",
        [Parameter(Mandatory=$False)]
        [bool]$lite = $False
    )

    $packageVersion = Get-KiCad-PackageVersion
    $kicadVersion = Get-KiCad-Version
    $nsisArch = Get-NSISArch -Arch $arch
    
    Write-Host "Packaging Portable Version" -ForegroundColor Cyan
    if( $lite ) { Write-Host "Lite package" -ForegroundColor Cyan }
    Write-Host "Package Version: $packageVersion"

    $buildName = Get-Build-Name -Arch $arch -BuildType $buildType
    $destRoot = Join-Path -Path $PSScriptRoot -ChildPath ".out\$buildName\"

    if (-not (Test-Path $destRoot)) {
        Write-Error "Output directory $destRoot not found!"
        Exit [ExitCodes]::PackageFail
    }

    $liteTag = if( $lite ) { "-lite" } else { "" }
    $outFileName = "$($buildConfig.output_prefix)$packageVersion-$nsisArch$liteTag.zip"
    $outFilePath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath $outFileName

    # Zip the entire output directory content
    # We zip contents of destRoot into the zip
    7za a -tzip -mm=lzma -bsp0 $outFilePath "$destRoot\*" -r

    if ($LastExitCode -ne 0) {
        Write-Error "Error creating portable zip package"
        Exit [ExitCodes]::PackageFail
    }

    Write-Host "Portable package created: $outFilePath" -ForegroundColor Green
}

function Create-AppxManifest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [string]$SourcePath,
        [Parameter(Mandatory=$True)]
        [string]$DestPath,
        [Parameter(Mandatory=$True)]
        [string]$KiCadVersion,
        [Parameter(Mandatory=$True)]
        [string]$Arch,
        [Parameter(Mandatory=$True)]
        [string]$PackageVersion,
        [Parameter(Mandatory=$True)]
        [string]$IdentityPublisher,
        [Parameter(Mandatory=$True)]
        [string]$IdentityName,
        [Parameter(Mandatory=$True)]
        [string]$PublisherDisplayName
    )

    $manifest = Get-Content -Path $SourcePath

    $manifest = $manifest.replace("[PACKAGE_VERSION]", $PackageVersion)
    $manifest = $manifest.replace("[ARCH]", $Arch)
    $manifest = $manifest.replace("[KICAD_VERSION]", $KiCadVersion)
    

    $manifest = $manifest.replace("[IDENTITY_PUBLISHER]", $IdentityPublisher)
    $manifest = $manifest.replace("[IDENTITY_NAME]", $IdentityName)
    $manifest = $manifest.replace("[PUBLISHER_DISPLAY_NAME]", $PublisherDisplayName)
    Set-Content -Path $DestPath -Value $manifest
}

function Start-Package-Msix {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch,
        [Parameter(Mandatory=$False)]
        [ValidateSet('Release', 'Debug')]
        [string]$buildType = "Release",
        [Parameter(Mandatory=$False)]
        [bool]$includeVcpkgDebugSymbols = $False,
        [Parameter(Mandatory=$False)]
        [bool]$lite = $False,
        [Parameter(Mandatory=$False)]
        [bool]$postCleanup = $False,
        [Parameter(Mandatory=$False)]
        [string]$version = ""
    )

    # need msix packaging tools
    Set-MSVCEnvironment -Arch $arch -VersionMin $settings.VsVersionMin -VersionMax $settings.VsVersionMax
    
    # TODO handle this better for nightlies
    $packageVersion = Get-KiCad-PackageVersion-Msix
    $kicadVersion = Get-KiCad-Version

    Write-Host "Package Version: $packageVersion"
    Write-Host "KiCad Version: $kicadVersion"
    if($lite) {
        Write-Host "Lite package"
    }
    else {
        Write-Host "Full package"
    }

    $buildName = Get-Build-Name -Arch $arch -BuildType $buildType

    $buildSource = Join-Path -Path $PSScriptRoot -ChildPath ".out\$buildName\"

    $destRoot = Join-Path -Path $BuilderPaths.OutRoot -ChildPath "\msix-$buildName"
    $destRootVfs = Join-Path -Path $destRoot -ChildPath "\VFS\ProgramFilesX64\KiCad\5.99\"

    if( -not (Test-Path $destRootVfs) )
    {
        New-Item -Path $destRootVfs -ItemType "directory"
    }

    Copy-Item "${buildSource}\*" -Destination $destRootVfs -Recurse -Force


    ## now nsis
    $msixSource = Join-Path -Path $PSScriptRoot -ChildPath "msix\$version"
    Write-Host "Copying msix $msixSource to $destRoot"
    Copy-Item "${msixSource}\*" -Exclude "*.template" -Destination $destRoot -Recurse -Force

    $msixManifestSource = Join-Path -Path $PSScriptRoot -ChildPath "msix\$version\AppxManifest.xml.template"
    $msixManifestDest= Join-Path -Path $destRoot -ChildPath "AppxManifest.xml" 
    Create-AppxManifest -SourcePath $msixManifestSource `
                        -DestPath $msixManifestDest `
                        -KiCadVersion $kicadVersion `
                        -PackageVersion $packageVersion `
                        -Arch "x64" `
                        -IdentityPublisher "CN=深圳华秋电子有限公司" `
                        -IdentityName "KiCad.KiCad" `
                        -PublisherDisplayName "深圳华秋电子有限公司"

    $priFilePath = Join-Path -Path $destRoot -ChildPath "priconfig.xml"
    #makepri createconfig /cf priconfig.xml /dq en-US
    Push-Location $destRoot
    Write-Host "Running makepri"
    makepri new /pr "$destRoot" /cf "$priFilePath" /o
    if( $LastExitCode -ne 0 )
    {
        Write-Error "Error generating resource pack"
        Exit [ExitCodes]::MakePriFailure
    }
    Pop-Location
    
    Write-Host "Running makeappx"
    $outFileName = "$($buildConfig.output_prefix)$packageVersion-$arch.msix"
    $outFilePath = Join-Path -Path $BuilderPaths.OutRoot -ChildPath $outFileName
    makeappx pack /d "$destRoot" /p "$outFilePath" /o 
    if( $LastExitCode -ne 0 )
    {
        Write-Error "Error generating appx package"
        Exit [ExitCodes]::MakeAppxFailure
    }

    Write-Host "Msix built!" -ForegroundColor Green
    if( $postCleanup )
    {
        Write-Host "Cleanup: Removing intermediate build folder $destRoot"
        Remove-Item $destRoot -Recurse -ErrorAction SilentlyContinue
    }
}


function Generate-Msix-Assets {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [string]$version
    )


    $iconSources = Join-Path -Path $PSScriptRoot -ChildPath "msix\$version\bundleassets\sources\"

    if( -not (Test-Path $iconSources) )
    {
        Write-Error "Version icon msix icon sources do not exist"
        Exit [ExitCodes]::InvalidMsixVersion
    }

    
    $iconDest = Join-Path -Path $PSScriptRoot -ChildPath "msix\$version\bundleassets\png\"

    Remove-Item $iconDest -Recurse -ErrorAction SilentlyContinue
    New-Item $iconDest -ItemType "directory"

    $kicadStoreIconSource = Join-Path -Path $iconSources -ChildPath "icon_kicad.svg"
    $kicadStoreIconDest = Join-Path -Path $iconSources -ChildPath "icon_kicad_store.svg"
    Convert-Svg -Svg $kicadStoreIconSource -Width 300 -Height 300 -Out "$iconDest/icon_kicad_store.png"

    $icons = Get-ChildItem $iconSources -Filter icon*.svg
    foreach ($f in $icons){
        $basePath = "$iconDest/$($f.BaseName)"
        New-TileIcons  -Svg $f.FullName -Out $basePath
    }
    
}


function Set-Config {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$False)]
        [string]$VcpkgPath,
        [Parameter(Mandatory=$False)]
        [bool]$UseMsvcCmake,
        [Parameter(Mandatory=$False)]
        [string]$SentryDsn
    )

    if( $VcpkgPath -ne "" ) {
        $settings.VcpkgPath = $VcpkgPath
        if ( -Not (Test-Path $VcpkgPath) ) {
            Write-Error "Invalid vcpkg path"
            Exit [ExitCodes]::ConfigError
        }
    }

    $settings.UseMsvcCmake = $UseMsvcCmake

    if( $VcpkgPath -ne "" ) {
        $settings.SentryDsn = $SentryDsn
    }

    $settings | ConvertTo-Json -Compress | Set-Content -Path $settingsPath
}


function Start-Env {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$True)]
        [Arch]$arch
    )

    Write-Host "Setting up build environment" -ForegroundColor Green

    Start-Init

    Set-MSVCEnvironment -Arch $arch -VersionMin $settings.VsVersionMin -VersionMax $settings.VsVersionMax
}



###
# Decode and execute the selected script stage
###

if( $Config )
{
    Set-Config -VcpkgPath $VcpkgPath -UseMsvcCmake $UseMsvcCmake -SentryDsn $SentryDsn
}

if( $Init )
{
    Start-Init
}

if( $Env )
{
    Start-Env -arch $Arch
}

if( $Vcpkg )
{
    Build-Vcpkg -arch $Arch -latest $True
}

if( $Build )
{
    Start-Build -arch $Arch -buildType $buildConfig.build_mode -latest $Latest -portable $Portable -skipCopilot $SkipCopilot -noWxPython $NoWxPython
}

if( $MsixAssets )
{
    Generate-Msix-Assets -version $Version
}

if( $PreparePackage -or ($Package -and $Prepare) )
{
    Start-Prepare-Package -arch $Arch -buildType $buildConfig.build_mode -includeVcpkgDebugSymbols $false -lite $Lite -sign $Sign -sentryArtifact $SentryArtifact -portable $Portable
}

if( $PackageSentry )
{
    Start-Bundle-Sentry -arch $Arch -buildType $buildConfig.build_mode
}

if( $Package )
{
    if( $Portable ) {
        Start-Package-Portable -arch $Arch -buildType $buildConfig.build_mode -lite $Lite
    }
    elseif( $PackType -eq 'nsis' )
    {
        Start-Package-Nsis -arch $Arch -buildType $buildConfig.build_mode -includeVcpkgDebugSymbols $false -lite $Lite -postCleanup $PostCleanup -sign $Sign
    }
    elseif( $PackType -eq 'msix' )
    {
        if( $Lite )
        {
            Write-Error "-Lite switched not supported for Msix build types"
            Exit [ExitCodes]::UnsupportedSwitch
        }

        Start-Package-Msix -arch $Arch -buildType $BuildType -includeVcpkgDebugSymbols $IncludeVcpkgDebugSymbols -version $Version -postCleanup $PostCleanup
    }
    
    if( $DebugSymbols )
    {
        Start-Package-Pdb -arch $Arch -buildType $buildConfig.build_mode
    }
}