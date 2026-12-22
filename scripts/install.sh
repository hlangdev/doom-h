#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
# Copyright (c) 2026 buntatoes
#
# Install redoubt on Linux, FreeBSD, and macOS into /opt/redoubt
# (or $HOME/.local/opt/redoubt with --user) and register desktop/app launchers.
#
# Remote usage:
#   curl -fsSL https://raw.githubusercontent.com/hlangdev/redoubt/main/scripts/install.sh | sh
# Local checkout usage:
#   ./scripts/install.sh --local [--user] [--prefix DIR] [--no-wads]

set -eu

REPO="${REDOUBT_REPO:-hlangdev/redoubt}"
VERSION="${REDOUBT_VERSION:-latest}"
FREEDOOM_VER="0.13.0"
FREEDOOM_URL="https://github.com/freedoom/freedoom/releases/download/v${FREEDOOM_VER}/freedoom-${FREEDOOM_VER}.zip"

UNAME_S="$(uname -s | tr '[:upper:]' '[:lower:]')"
case "$UNAME_S" in
  linux) OS="linux" ;;
  freebsd) OS="freebsd" ;;
  darwin) OS="darwin" ;;
  *)
    echo "redoubt install: unsupported operating system '$UNAME_S'" >&2
    exit 1
    ;;
esac

UNAME_M="$(uname -m)"
case "$UNAME_M" in
  x86_64|amd64) ARCH="x86_64" ;;
  aarch64|arm64) ARCH="aarch64" ;;
  *)
    echo "redoubt install: unsupported architecture '$UNAME_M'" >&2
    exit 1
    ;;
esac

PREFIX="/opt/redoubt"
BIN_LINK_DIR="/usr/local/bin"
USER_MODE=0
LOCAL_MODE=0
FETCH_WADS=1
PREFIX_SET=0

while [ $# -gt 0 ]; do
  case "$1" in
    --user)
      USER_MODE=1
      if [ "$PREFIX_SET" -eq 0 ]; then
        PREFIX="$HOME/.local/opt/redoubt"
      fi
      ;;
    --prefix)
      shift
      PREFIX="$1"
      PREFIX_SET=1
      ;;
    --prefix=*)
      PREFIX="${1#--prefix=}"
      PREFIX_SET=1
      ;;
    --version)
      shift
      VERSION="$1"
      ;;
    --version=*)
      VERSION="${1#--version=}"
      ;;
    --local)
      LOCAL_MODE=1
      ;;
    --no-wads)
      FETCH_WADS=0
      ;;
    -h|--help)
      echo "Usage: install.sh [--user] [--prefix DIR] [--version TAG] [--local] [--no-wads]"
      exit 0
      ;;
    *)
      echo "redoubt install: unknown option '$1'" >&2
      exit 1
      ;;
  esac
  shift
done

SUDO=""
if [ "$USER_MODE" -eq 0 ]; then
  if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
      SUDO="sudo"
    elif command -v doas >/dev/null 2>&1; then
      SUDO="doas"
    else
      echo "redoubt install: /opt requires root or sudo; falling back to $HOME/.local/opt/redoubt"
      USER_MODE=1
      if [ "$PREFIX_SET" -eq 0 ]; then
        PREFIX="$HOME/.local/opt/redoubt"
      fi
    fi
  fi
fi

if [ "$USER_MODE" -eq 1 ]; then
  BIN_LINK_DIR="$HOME/.local/bin"
elif [ "$OS" = "darwin" ]; then
  if [ -d /opt/homebrew/bin ] && [ -w /opt/homebrew/bin ]; then
    BIN_LINK_DIR="/opt/homebrew/bin"
  elif [ -d /opt/homebrew/bin ] && [ ! -d /usr/local/bin ]; then
    BIN_LINK_DIR="/opt/homebrew/bin"
  else
    BIN_LINK_DIR="/usr/local/bin"
  fi
else
  BIN_LINK_DIR="/usr/local/bin"
fi

run_priv() {
  if [ -n "$SUDO" ]; then
    $SUDO "$@"
  else
    "$@"
  fi
}

download_file() {
  url="$1"
  out="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$out"
  elif command -v fetch >/dev/null 2>&1; then
    fetch -q -o "$out" "$url"
  else
    echo "redoubt install: neither curl nor fetch is available." >&2
    return 1
  fi
}

run_make() {
  if [ "$OS" = "freebsd" ] && command -v gmake >/dev/null 2>&1; then
    gmake "$@"
  elif command -v make >/dev/null 2>&1; then
    make "$@"
  elif command -v gmake >/dev/null 2>&1; then
    gmake "$@"
  else
    echo "redoubt install: make is not installed." >&2
    return 1
  fi
}

TMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

SRC_BIN=""
SRC_SVG=""
ROOT_DIR=""

if [ "$LOCAL_MODE" -eq 1 ]; then
  SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
  ROOT_DIR="$(dirname -- "$SCRIPT_DIR")"
  if [ ! -x "$ROOT_DIR/build/redoubt" ]; then
    run_make -C "$ROOT_DIR" build
  fi
  SRC_BIN="$ROOT_DIR/build/redoubt"
  SRC_SVG="$ROOT_DIR/assets/redoubt.svg"
else
  ASSET="redoubt-${OS}-${ARCH}.tar.gz"
  if [ "$VERSION" = "latest" ]; then
    DL_URL="https://github.com/${REPO}/releases/latest/download/${ASSET}"
  else
    DL_URL="https://github.com/${REPO}/releases/download/${VERSION}/${ASSET}"
  fi

  echo "Downloading ${DL_URL}..."
  if download_file "$DL_URL" "$TMP_DIR/${ASSET}" 2>/dev/null; then
    tar -xzf "$TMP_DIR/${ASSET}" -C "$TMP_DIR"
    SRC_BIN="$(find "$TMP_DIR" -maxdepth 3 -type f -name redoubt | head -n 1)"
    SRC_SVG="$(find "$TMP_DIR" -maxdepth 3 -type f -name redoubt.svg | head -n 1 || true)"
  elif command -v hlc >/dev/null 2>&1 && command -v git >/dev/null 2>&1; then
    echo "Release archive not found; building redoubt from source with hlc..."
    git clone --depth 1 "https://github.com/${REPO}.git" "$TMP_DIR/redoubt"
    git clone --depth 1 "https://github.com/hlangdev/hllibs.git" "$TMP_DIR/hllibs"
    run_make -C "$TMP_DIR/redoubt" build
    SRC_BIN="$TMP_DIR/redoubt/build/redoubt"
    SRC_SVG="$TMP_DIR/redoubt/assets/redoubt.svg"
  else
    echo "redoubt install: failed to download release archive and hlc is not installed." >&2
    exit 1
  fi
fi

if [ -z "$SRC_BIN" ] || [ ! -f "$SRC_BIN" ]; then
  echo "redoubt install: compiled redoubt binary not found." >&2
  exit 1
fi

run_priv mkdir -p "$PREFIX/bin" "$PREFIX/share/redoubt"
run_priv cp "$SRC_BIN" "$PREFIX/bin/redoubt"
run_priv chmod 755 "$PREFIX/bin/redoubt"

if [ -d "$BIN_LINK_DIR" ] && [ -w "$BIN_LINK_DIR" ]; then
  ln -sf "$PREFIX/bin/redoubt" "$BIN_LINK_DIR/redoubt"
else
  run_priv mkdir -p "$BIN_LINK_DIR"
  run_priv ln -sf "$PREFIX/bin/redoubt" "$BIN_LINK_DIR/redoubt"
fi

# Register desktop launcher or macOS .app bundle
LAUNCHER_MSG=""
if [ "$OS" = "darwin" ]; then
  if [ "$USER_MODE" -eq 1 ]; then
    APP_BUNDLE="$HOME/Applications/redoubt.app"
    APP_PRIV=0
  else
    APP_BUNDLE="/Applications/redoubt.app"
    if [ -d /Applications ] && [ -w /Applications ]; then
      APP_PRIV=0
    else
      APP_PRIV=1
    fi
  fi

  mkdir -p "$TMP_DIR/redoubt.app/Contents/MacOS" "$TMP_DIR/redoubt.app/Contents/Resources"
  cat > "$TMP_DIR/redoubt.app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>redoubt</string>
  <key>CFBundleDisplayName</key>
  <string>redoubt</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.hlangdev.redoubt</string>
  <key>CFBundleVersion</key>
  <string>0.1.0</string>
  <key>CFBundleShortVersionString</key>
  <string>0.1.0</string>
  <key>CFBundleExecutable</key>
  <string>redoubt</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.action-games</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

  cat > "$TMP_DIR/redoubt.app/Contents/MacOS/redoubt" <<EOF
#!/bin/sh
exec "${PREFIX}/bin/redoubt" "\$@"
EOF
  chmod 755 "$TMP_DIR/redoubt.app/Contents/MacOS/redoubt"

  if [ -n "$SRC_SVG" ] && [ -f "$SRC_SVG" ]; then
    cp "$SRC_SVG" "$TMP_DIR/redoubt.app/Contents/Resources/redoubt.svg"
  fi

  APP_PARENT="$(dirname -- "$APP_BUNDLE")"
  if [ "$APP_PRIV" -eq 1 ]; then
    run_priv mkdir -p "$APP_PARENT"
    run_priv rm -rf "$APP_BUNDLE"
    run_priv cp -R "$TMP_DIR/redoubt.app" "$APP_BUNDLE"
  else
    mkdir -p "$APP_PARENT"
    rm -rf "$APP_BUNDLE"
    cp -R "$TMP_DIR/redoubt.app" "$APP_BUNDLE"
  fi
  LAUNCHER_MSG="App bundle installed at $APP_BUNDLE"
else
  USER_DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
  USER_APPS_DIR="$USER_DATA_DIR/applications"
  USER_ICON_ROOT="$USER_DATA_DIR/icons/hicolor"
  USER_ICONS_DIR="$USER_ICON_ROOT/scalable/apps"
  mkdir -p "$USER_APPS_DIR" "$USER_ICONS_DIR"

  if [ "$OS" = "freebsd" ]; then
    SYS_APPS_DIR="/usr/local/share/applications"
    SYS_ICON_ROOT="/usr/local/share/icons/hicolor"
  else
    SYS_APPS_DIR="/usr/share/applications"
    SYS_ICON_ROOT="/usr/share/icons/hicolor"
  fi
  SYS_ICONS_DIR="$SYS_ICON_ROOT/scalable/apps"

  if [ -n "$SRC_SVG" ] && [ -f "$SRC_SVG" ]; then
    cp "$SRC_SVG" "$USER_ICONS_DIR/redoubt.svg"
    if [ "$USER_MODE" -eq 0 ]; then
      run_priv mkdir -p "$SYS_ICONS_DIR"
      run_priv cp "$SRC_SVG" "$SYS_ICONS_DIR/redoubt.svg"
    fi
  fi

  DESKTOP_CONTENT="[Desktop Entry]
Type=Application
Name=redoubt
GenericName=First-Person Shooter Engine
Comment=Independent 2.5D WAD/BSP first-person engine written in H
TryExec=${PREFIX}/bin/redoubt
Exec=${PREFIX}/bin/redoubt
Icon=redoubt
Terminal=false
Categories=Game;ActionGame;
Keywords=freedoom;fps;wad;game;
StartupWMClass=redoubt
"

  printf '%s' "$DESKTOP_CONTENT" > "$USER_APPS_DIR/redoubt.desktop"
  if [ "$USER_MODE" -eq 0 ]; then
    printf '%s' "$DESKTOP_CONTENT" > "$TMP_DIR/redoubt.desktop"
    run_priv mkdir -p "$SYS_APPS_DIR"
    run_priv cp "$TMP_DIR/redoubt.desktop" "$SYS_APPS_DIR/redoubt.desktop"
  fi

  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$USER_APPS_DIR" >/dev/null 2>&1 || true
    if [ "$USER_MODE" -eq 0 ] && [ -d "$SYS_APPS_DIR" ]; then
      run_priv update-desktop-database "$SYS_APPS_DIR" >/dev/null 2>&1 || true
    fi
  fi

  if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t "$USER_ICON_ROOT" >/dev/null 2>&1 || true
    if [ "$USER_MODE" -eq 0 ] && [ -d "$SYS_ICON_ROOT" ]; then
      run_priv gtk-update-icon-cache -f -t "$SYS_ICON_ROOT" >/dev/null 2>&1 || true
    fi
  fi

  LAUNCHER_MSG="Desktop launcher registered at $USER_APPS_DIR/redoubt.desktop"
fi

# Install Freedoom WADs (BSD-3-Clause) if requested
if [ "$FETCH_WADS" -eq 1 ]; then
  cat > "$TMP_DIR/FREEDOOM-COPYING.txt" <<'FREEDOOM_LICENSE'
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
FREEDOOM_LICENSE
  run_priv cp "$TMP_DIR/FREEDOOM-COPYING.txt" "$PREFIX/share/redoubt/FREEDOOM-COPYING.txt"
  run_priv chmod 644 "$PREFIX/share/redoubt/FREEDOOM-COPYING.txt"

  if [ "$LOCAL_MODE" -eq 1 ] && [ -f "$ROOT_DIR/.local-wads/freedoom1.wad" ]; then
    run_priv cp "$ROOT_DIR/.local-wads/freedoom1.wad" "$PREFIX/share/redoubt/freedoom1.wad"
    if [ -f "$ROOT_DIR/.local-wads/freedoom2.wad" ]; then
      run_priv cp "$ROOT_DIR/.local-wads/freedoom2.wad" "$PREFIX/share/redoubt/freedoom2.wad"
    fi
  elif [ ! -f "$PREFIX/share/redoubt/freedoom1.wad" ]; then
    echo "Fetching Freedoom ${FREEDOOM_VER} (BSD-3-Clause)..."
    if download_file "$FREEDOOM_URL" "$TMP_DIR/freedoom.zip"; then
      mkdir -p "$TMP_DIR/wads"
      if command -v unzip >/dev/null 2>&1; then
        unzip -q -j "$TMP_DIR/freedoom.zip" "*/freedoom1.wad" "*/freedoom2.wad" -d "$TMP_DIR/wads"
      elif command -v python3 >/dev/null 2>&1; then
        python3 -c '
import os, sys, zipfile
os.makedirs(sys.argv[2], exist_ok=True)
with zipfile.ZipFile(sys.argv[1]) as zf:
    for info in zf.infolist():
        b = os.path.basename(info.filename)
        if b in ("freedoom1.wad", "freedoom2.wad"):
            with zf.open(info) as s, open(os.path.join(sys.argv[2], b), "wb") as d:
                d.write(s.read())
' "$TMP_DIR/freedoom.zip" "$TMP_DIR/wads"
      elif [ "$OS" = "freebsd" ] || [ "$OS" = "darwin" ]; then
        tar -xf "$TMP_DIR/freedoom.zip" -C "$TMP_DIR/wads"
      fi

      WAD1="$(find "$TMP_DIR/wads" -maxdepth 3 -type f -name freedoom1.wad | head -n 1 || true)"
      WAD2="$(find "$TMP_DIR/wads" -maxdepth 3 -type f -name freedoom2.wad | head -n 1 || true)"
      if [ -n "$WAD1" ] && [ -f "$WAD1" ]; then
        run_priv cp "$WAD1" "$PREFIX/share/redoubt/freedoom1.wad"
        run_priv chmod 644 "$PREFIX/share/redoubt/freedoom1.wad"
      fi
      if [ -n "$WAD2" ] && [ -f "$WAD2" ]; then
        run_priv cp "$WAD2" "$PREFIX/share/redoubt/freedoom2.wad"
        run_priv chmod 644 "$PREFIX/share/redoubt/freedoom2.wad"
      fi
    else
      echo "redoubt install: skipped Freedoom download (built-in --demo IWAD still works)."
    fi
  fi
fi

echo "Installed redoubt to $PREFIX/bin/redoubt (linked at $BIN_LINK_DIR/redoubt)"
echo "$LAUNCHER_MSG"
