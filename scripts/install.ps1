# SPDX-License-Identifier: BSD-3-Clause
# Copyright (c) 2026 buntatoes
#
# Install redoubt on Windows into %LOCALAPPDATA%\Programs\redoubt
# (or C:\Program Files\redoubt with -System), add bin to PATH, create a Start
# Menu shortcut, and download BSD-3-Clause Freedoom 0.13.0 WADs.
#
# Remote usage:
#   irm https://raw.githubusercontent.com/hlangdev/redoubt/main/scripts/install.ps1 | iex
# Local checkout usage:
#   .\scripts\install.ps1 -Local [-System] [-Prefix DIR] [-NoWads]

[CmdletBinding()]
param(
    [switch]$System,
    [string]$Prefix,
    [switch]$Local,
    [switch]$NoWads,
    [string]$Version = "latest"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$Repo = if ($env:REDOUBT_REPO) { $env:REDOUBT_REPO } else { "hlangdev/redoubt" }
if ($Version -eq "latest" -and $env:REDOUBT_VERSION) {
    $Version = $env:REDOUBT_VERSION
}

$FreedoomVer = "0.13.0"
$FreedoomUrl = "https://github.com/freedoom/freedoom/releases/download/v$FreedoomVer/freedoom-$FreedoomVer.zip"

if ([string]::IsNullOrWhiteSpace($Prefix)) {
    if ($System) {
        $ProgramFilesRoot = if ($env:ProgramFiles) { $env:ProgramFiles } else { "C:\Program Files" }
        $Prefix = Join-Path $ProgramFilesRoot "redoubt"
    } else {
        $LocalAppDataRoot = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { Join-Path $HOME "AppData\Local" }
        $Prefix = Join-Path $LocalAppDataRoot "Programs\redoubt"
    }
}

function Assert-ZipArchiveSafe {
    param(
        [Parameter(Mandatory = $true)][string]$ZipPath,
        [Parameter(Mandatory = $true)][string]$DestinationDir
    )

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $destFull = [System.IO.Path]::GetFullPath($DestinationDir)
    if (-not $destFull.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $destFull = $destFull + [System.IO.Path]::DirectorySeparatorChar
    }

    $archive = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
    try {
        foreach ($entry in $archive.Entries) {
            $entryName = $entry.FullName
            if ([string]::IsNullOrEmpty($entryName)) {
                continue
            }
            if ([System.IO.Path]::IsPathRooted($entryName) -or $entryName.StartsWith("/") -or $entryName.StartsWith("\")) {
                throw "Unsafe rooted path in archive: $entryName"
            }
            $candidate = [System.IO.Path]::GetFullPath((Join-Path $DestinationDir $entryName))
            if (-not $candidate.StartsWith($destFull, [System.StringComparison]::OrdinalIgnoreCase)) {
                throw "Unsafe path traversal detected in archive: $entryName"
            }
        }
    } finally {
        $archive.Dispose()
    }
}

function Expand-ZipSafe {
    param(
        [Parameter(Mandatory = $true)][string]$ZipPath,
        [Parameter(Mandatory = $true)][string]$DestinationDir
    )

    New-Item -ItemType Directory -Path $DestinationDir -Force | Out-Null
    Assert-ZipArchiveSafe -ZipPath $ZipPath -DestinationDir $DestinationDir
    Expand-Archive -Path $ZipPath -DestinationPath $DestinationDir -Force
}

function Add-ToPathClean {
    param(
        [Parameter(Mandatory = $true)][string]$DirToAdd,
        [Parameter(Mandatory = $true)][string]$Scope
    )

    $normalizedTarget = $DirToAdd.Trim().TrimEnd('\', '/')
    $currentPath = [Environment]::GetEnvironmentVariable("Path", $Scope)
    $entries = @()
    if (-not [string]::IsNullOrEmpty($currentPath)) {
        $entries = $currentPath.Split(';') | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    }

    $alreadyPresent = $false
    foreach ($entry in $entries) {
        if ($entry.Trim().TrimEnd('\', '/').Equals($normalizedTarget, [System.StringComparison]::OrdinalIgnoreCase)) {
            $alreadyPresent = $true
            break
        }
    }

    if (-not $alreadyPresent) {
        $updated = if ($entries.Count -gt 0) { ($entries + $DirToAdd) -join ';' } else { $DirToAdd }
        [Environment]::SetEnvironmentVariable("Path", $updated, $Scope)
    }

    $sessionEntries = @()
    if (-not [string]::IsNullOrEmpty($env:Path)) {
        $sessionEntries = $env:Path.Split(';') | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    }
    $inSession = $false
    foreach ($entry in $sessionEntries) {
        if ($entry.Trim().TrimEnd('\', '/').Equals($normalizedTarget, [System.StringComparison]::OrdinalIgnoreCase)) {
            $inSession = $true
            break
        }
    }
    if (-not $inSession) {
        $env:Path = if ($sessionEntries.Count -gt 0) { ($sessionEntries + $DirToAdd) -join ';' } else { $DirToAdd }
    }
}

$TmpDir = Join-Path ([System.IO.Path]::GetTempPath()) ("redoubt-install-" + [Guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $TmpDir -Force | Out-Null

try {
    $SrcBin = $null
    $RootDir = $null

    if ($Local) {
        if ($PSScriptRoot) {
            $RootDir = Split-Path -Parent $PSScriptRoot
        } else {
            $RootDir = (Get-Location).Path
        }
        $BuiltBin = Join-Path $RootDir "build\redoubt.exe"
        if (-not (Test-Path $BuiltBin)) {
            if (-not (Get-Command hlc -ErrorAction SilentlyContinue)) {
                throw "redoubt install: build\redoubt.exe not found and hlc is not installed."
            }
            New-Item -ItemType Directory -Path (Join-Path $RootDir "build") -Force | Out-Null
            Push-Location $RootDir
            try {
                & hlc build -O2 -I src -o "build\redoubt.exe"
                if ($LASTEXITCODE -ne 0) {
                    throw "hlc build failed with exit code $LASTEXITCODE"
                }
            } finally {
                Pop-Location
            }
        }
        $SrcBin = $BuiltBin
    } else {
        $Asset = "redoubt-windows-x86_64.zip"
        if ($Version -eq "latest") {
            $DlUrl = "https://github.com/$Repo/releases/latest/download/$Asset"
        } else {
            $DlUrl = "https://github.com/$Repo/releases/download/$Version/$Asset"
        }

        $ArchivePath = Join-Path $TmpDir $Asset
        $ExtractDir = Join-Path $TmpDir "release"
        $Downloaded = $false

        Write-Host "Downloading $DlUrl..."
        try {
            Invoke-WebRequest -Uri $DlUrl -OutFile $ArchivePath -UseBasicParsing
            $Downloaded = $true
        } catch {
            $Downloaded = $false
        }

        if ($Downloaded -and (Test-Path $ArchivePath)) {
            Expand-ZipSafe -ZipPath $ArchivePath -DestinationDir $ExtractDir
            $BinFile = Get-ChildItem -Path $ExtractDir -Filter "redoubt.exe" -File -Recurse | Select-Object -First 1
            if ($BinFile) {
                $SrcBin = $BinFile.FullName
            }
        } elseif ((Get-Command hlc -ErrorAction SilentlyContinue) -and (Get-Command git -ErrorAction SilentlyContinue)) {
            Write-Host "Release archive not found; building redoubt from source with hlc..."
            $CloneRedoubt = Join-Path $TmpDir "redoubt"
            $CloneLibs = Join-Path $TmpDir "hllibs"
            & git clone --depth 1 "https://github.com/$Repo.git" $CloneRedoubt
            if ($LASTEXITCODE -ne 0) { throw "git clone redoubt failed." }
            & git clone --depth 1 "https://github.com/hlangdev/hllibs.git" $CloneLibs
            if ($LASTEXITCODE -ne 0) { throw "git clone hllibs failed." }

            New-Item -ItemType Directory -Path (Join-Path $CloneRedoubt "build") -Force | Out-Null
            Push-Location $CloneRedoubt
            try {
                & hlc build -O2 -I src -o "build\redoubt.exe"
                if ($LASTEXITCODE -ne 0) {
                    throw "hlc build failed with exit code $LASTEXITCODE"
                }
            } finally {
                Pop-Location
            }
            $SrcBin = Join-Path $CloneRedoubt "build\redoubt.exe"
        } else {
            throw "redoubt install: failed to download release archive and hlc/git are not installed."
        }
    }

    if ([string]::IsNullOrWhiteSpace($SrcBin) -or -not (Test-Path $SrcBin)) {
        throw "redoubt install: compiled redoubt.exe binary not found."
    }

    $BinDir = Join-Path $Prefix "bin"
    $ShareDir = Join-Path $Prefix "share\redoubt"
    New-Item -ItemType Directory -Path $BinDir -Force | Out-Null
    New-Item -ItemType Directory -Path $ShareDir -Force | Out-Null

    $TargetExe = Join-Path $BinDir "redoubt.exe"
    Copy-Item -Path $SrcBin -Destination $TargetExe -Force

    # Add <Prefix>\bin to PATH without duplicates
    $PathScope = if ($System) { "Machine" } else { "User" }
    Add-ToPathClean -DirToAdd $BinDir -Scope $PathScope

    # Create Start Menu shortcut via WScript.Shell COM object
    $StartMenuPrograms = if ($System -and $env:ProgramData) {
        Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs"
    } else {
        Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"
    }
    New-Item -ItemType Directory -Path $StartMenuPrograms -Force | Out-Null
    $ShortcutPath = Join-Path $StartMenuPrograms "redoubt.lnk"
    $WScriptShell = New-Object -ComObject WScript.Shell
    $Shortcut = $WScriptShell.CreateShortcut($ShortcutPath)
    $Shortcut.TargetPath = $TargetExe
    $Shortcut.WorkingDirectory = $Prefix
    $Shortcut.Description = "Independent 2.5D WAD/BSP first-person engine written in H"
    $Shortcut.IconLocation = "$TargetExe,0"
    $Shortcut.Save()

    # Download & extract BSD-3-Clause Freedoom 0.13.0 WADs unless -NoWads
    if (-not $NoWads) {
        $FreedoomNotice = @'
Copyright © 2001-2024
Contributors to the Freedoom project.  All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

  * Redistributions of source code must retain the above copyright
    notice, this list of conditions and the following disclaimer.
  * Redistributions in binary form must reproduce the above copyright
    notice, this list of conditions and the following disclaimer in the
    documentation and/or other materials provided with the distribution.
  * Neither the name of the Freedoom project nor the names of its
    contributors may be used to endorse or promote products derived from
    this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS “AS
IS” AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED
TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A
PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER
OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR
PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

For a list of contributors to the Freedoom project, see the file
CREDITS.
'@
        Set-Content -LiteralPath (Join-Path $ShareDir "FREEDOOM-COPYING.txt") -Value $FreedoomNotice -Encoding UTF8

        $LocalWad1 = if ($Local -and $RootDir) { Join-Path $RootDir ".local-wads\freedoom1.wad" } else { $null }
        $LocalWad2 = if ($Local -and $RootDir) { Join-Path $RootDir ".local-wads\freedoom2.wad" } else { $null }
        $DestWad1 = Join-Path $ShareDir "freedoom1.wad"
        $DestWad2 = Join-Path $ShareDir "freedoom2.wad"

        if ($LocalWad1 -and (Test-Path $LocalWad1)) {
            Copy-Item -Path $LocalWad1 -Destination $DestWad1 -Force
            if ($LocalWad2 -and (Test-Path $LocalWad2)) {
                Copy-Item -Path $LocalWad2 -Destination $DestWad2 -Force
            }
        } elseif (-not (Test-Path $DestWad1)) {
            Write-Host "Fetching Freedoom $FreedoomVer (BSD-3-Clause)..."
            $FreedoomZip = Join-Path $TmpDir "freedoom.zip"
            $FreedoomDir = Join-Path $TmpDir "freedoom"
            try {
                Invoke-WebRequest -Uri $FreedoomUrl -OutFile $FreedoomZip -UseBasicParsing
                Expand-ZipSafe -ZipPath $FreedoomZip -DestinationDir $FreedoomDir
                $Wad1File = Get-ChildItem -Path $FreedoomDir -Filter "freedoom1.wad" -File -Recurse | Select-Object -First 1
                $Wad2File = Get-ChildItem -Path $FreedoomDir -Filter "freedoom2.wad" -File -Recurse | Select-Object -First 1
                if ($Wad1File) {
                    Copy-Item -Path $Wad1File.FullName -Destination $DestWad1 -Force
                }
                if ($Wad2File) {
                    Copy-Item -Path $Wad2File.FullName -Destination $DestWad2 -Force
                }
            } catch {
                Write-Warning "redoubt install: skipped Freedoom download (built-in --demo IWAD still works)."
            }
        }
    }

    Write-Host "Installed redoubt to $TargetExe"
    Write-Host "Added $BinDir to $PathScope PATH"
    Write-Host "Start Menu shortcut created at $ShortcutPath"
    Write-Host "WAD search paths: $ShareDir (<exe_dir>\..\share\redoubt\) and %APPDATA%\redoubt\"
} finally {
    if (Test-Path $TmpDir) {
        Remove-Item -Path $TmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
