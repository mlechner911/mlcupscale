# Changelog

All notable changes to mlcupscale are documented here.
Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.0.5] — 2026-10-30

### Fixed
- Two CLI runs at the same time no longer fail with "text file busy" while unpacking the engine.
- CLI errors go to stderr, and an engine failure includes the engine's last output lines.
