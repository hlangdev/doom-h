# Changelog

All notable changes to `redoubt` are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- `NOTICE` covering BSD-3-Clause licensing, optional BSD-3-Clause Freedoom game data, `hllibs` and Osmium runtime utilities, and public WAD/DMX format interoperability notices.
- One-shot startup loading screen (`src/h_logo_data.hln`, `src/menu.hln`, `src/main.hln`) showing the H emblem, `"Developed by the H Project"` credit, and progress bar before cross-fading to the title menu (skippable after 0.35s, bypassed when `--skip-title`, `--demo`, `--procedural`, `--warp`, or `--headless-dump` is used).

### Fixed
- Preserve the Freedoom copyright notice, license conditions, and disclaimer alongside optional WADs in the POSIX and Windows installers, including existing installations.

## [0.1.0]

Initial release.

### Added
- Initial project scaffold, BSD-3-Clause license, and `Makefile` build/test/install targets.
- Runtime utilities (`hal_clock`, `hal_mem`, `png_codec`, `job_system`).
- Fixed-point 16.16 math and Binary Angle Measurement (BAM) trig tables (`src/fixed.hln`).
- Bounds-checked IWAD/PWAD archive, palette, colormap, texture, flat, patch, and DMX audio loader (`src/wad.hln`).
- Binary WAD/BSP map loader with BSP node, subsector, blockmap, and reject parsing (`src/map.hln`).
- Self-contained procedural `--demo` IWAD generator (`src/demo_wad.hln`) and endless `--procedural` floor generator with per-floor bosses (`src/procgen.hln`).
- 35 Hz gameplay simulation and physics (`src/physics.hln`, `src/world.hln`) covering movement, collision, doors, lifts, switches, hitscan and projectile weapons (`1`-`7`), enemy AI, pickups, and level progression.
- Software 32-bit ARGB8888 column/span renderer (`src/render.hln`, `src/render_types.hln`) supporting widescreen resolutions from `320x200` up to 4K (`3840x2160`), internal render scaling (`--scale`), HUD styles, and headless PNG/PPM frame dumps (`--headless-dump`).
- Interactive vector automap (`src/automap.hln`) with `Tab` toggle and scroll-wheel zoom.
- Spatial DMX audio mixer (`src/audio.hln`) backed by `hl_audio` with `--no-audio` null sink support.
- Menu overlays, persistent configuration, and save/load state (`src/menu.hln`) including `F7` quicksave and `F9` quickload.
- Native cross-platform windowing, pointer-lock mouselook, held-key input, gamepad controls, and CLI parsing (`src/main.hln`) via `hlwin`, `hl_gamepad`, and `hl_cli`.
- Cross-platform POSIX installer (`scripts/install.sh`) for Linux (Hyprland, KDE Plasma, GNOME desktop entry and hicolor icon registration), FreeBSD (`fetch`/`gmake` fallback and `/usr/local/share/applications`), and macOS (`/opt/homebrew/bin` or `/usr/local/bin` symlink and `.app` bundle for Spotlight and Launchpad).
- Windows PowerShell installer (`scripts/install.ps1`) with Zip-Slip archive validation, clean `PATH` updates, Start Menu shortcut creation, and Freedoom 0.13.0 WAD setup.
- Homebrew formula (`hlangdev/hlang/redoubt`) supporting macOS and Linux.
- Unit, renderer, gameplay/audio, procedural generation, and integration test suites (`tests/core_test.hln`, `tests/world_audio_test.hln`, `tests/render_test.hln`, `tests/procgen_test.hln`, `tests/integration_test.hln`).
