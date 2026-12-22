# redoubt

[![License: BSD-3-Clause](https://img.shields.io/badge/License-BSD--3--Clause-green.svg)](LICENSE)

`redoubt` is an independent 2.5D WAD/BSP first-person engine written in [H](https://h-lang.dev). It loads standard IWAD and PWAD archives (such as Freedoom) and includes a built-in `--demo` map and `--procedural` floor mode so it can run without external assets.

## Supported Platforms

- **Linux:** Wayland (Hyprland, KDE Plasma, GNOME) and X11
- **FreeBSD:** X11 and Wayland
- **macOS:** Native Cocoa windowing
- **Windows:** Native Win32 windowing

## Install

Linux, FreeBSD, and macOS (installs to `/opt/redoubt` with desktop or `.app` launcher and Freedoom WADs):

```sh
curl -fsSL https://raw.githubusercontent.com/hlangdev/redoubt/main/scripts/install.sh | sh
```

Homebrew (macOS and Linux):

```sh
brew install --HEAD hlangdev/hlang/redoubt
```

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/hlangdev/redoubt/main/scripts/install.ps1 | iex
```

## Build & Run

Building from source requires the [H compiler](https://github.com/hlangdev/h-lang) (`hlc`) and a sibling checkout of [hllibs](https://github.com/hlangdev/hllibs) (`hlwin`, `hl_audio`, `hl_gamepad`, `hl_cli`).

```sh
make build
make test
redoubt                  # auto-detects Freedoom WADs and window resolution
redoubt --demo           # built-in procedural demo map
redoubt --procedural     # endless procedural floors with bosses
```

## Controls

- **Move / Turn:** `WASD` or Arrow keys, mouse look (automatic pointer lock during gameplay)
- **Fire / Use / Run:** Left click or `Ctrl` to fire, `Space` or `E` to use, `Shift` to run
- **Weapons / HUD / Map:** `1`-`7` weapons, `-`/`=` HUD style, `Tab` automap (scroll to zoom)
- **Menus & Saves:** `Esc` menu, `F7` quicksave, `F9` quickload, gamepad support via `hl_gamepad`

## Release History

See [CHANGELOG.md](CHANGELOG.md) for notable changes.

## Licensing & Trademark Notice

Licensed under the [BSD 3-Clause License](LICENSE). See [NOTICE](NOTICE) for third-party component and interoperability notices.

`redoubt` is an independent engine written directly in H with no affiliation with, sponsorship by, or endorsement from id Software LLC or ZeniMax Media Inc. No commercial WAD files or third-party game assets are included in this repository.
