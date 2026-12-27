# Changelog

All notable changes to mlcupscale are documented here.
Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## Retired — 2026-12-27

mlcupscale is retired; 1.0.5 is the last version. Upscaling moves to MLC SD (0.8.0 and later).

## [1.0.5] — 2026-10-30

### Fixed
- Two CLI runs at the same time no longer fail with "text file busy" while unpacking the engine.
- CLI errors go to stderr, and an engine failure includes the engine's last output lines.
