# Changelog

All notable changes to Tidy are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.3] - 2026-12-18

### Added
- Release files carry a signed build provenance attestation; verify with
  `gh attestation verify Tidy-<version>.dmg --repo ndriyo/Tidy`.
- OpenSSF Scorecard analysis of the repository, with a README badge.
- SECURITY.md lists the private reporting link and fix and disclosure timelines.

### Changed
- Workflows run with least-privilege token permissions; all GitHub Actions
  are pinned to commit SHAs and kept current by Dependabot.
- CI treats compiler warnings as errors, reports TidyCore test coverage in
  the job summary, and checks formatting with `swift format`.
- Codebase formatted with `swift format` (no behaviour change).

## [0.1.2] - 2026-12-18

### Added
- Releases ship as a disk image (`Tidy-<version>.dmg`) with an Applications
  shortcut: open it and drag Tidy to Applications. The DMG is signed with a
  Developer ID, notarized and stapled. The `.zip` is still attached.

## [0.1.1] - 2026-12-18

### Added
- Final app icon: a storage disk being swept clean, on the teal brand gradient.
- The app declares the Utilities category.
- Release builds are produced by a GitHub Actions workflow: tests, universal
  build, Developer ID signing, notarization, stapling and upload, triggered by
  a version tag.

### Changed
- The app is signed with a Developer ID and notarized by Apple, so it opens
  without Gatekeeper warnings.

## [0.1.0] - 2026-12-18

First public pre-release.

### Added
- Guided Home, Review and Done flow with a storage ring, category cards,
  search and sort.
- 25 cleanup rules plus discovery of large files and `node_modules` folders.
- Detail sheet listing what is inside each item, with Quick Look and Reveal
  in Finder.
- Labels on every item (moved to the Trash, or removed for good) and a
  read-only history of past cleanups.
- Dry-run mode, a safety guard around every deletion, a menu-bar item,
  onboarding, light and dark mode, VoiceOver labels.

[Unreleased]: https://github.com/ndriyo/Tidy/compare/v0.1.3...HEAD
[0.1.3]: https://github.com/ndriyo/Tidy/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/ndriyo/Tidy/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/ndriyo/Tidy/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/ndriyo/Tidy/releases/tag/v0.1.0
