# Tidy

[![CI](https://github.com/ndriyo/Tidy/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ndriyo/Tidy/actions/workflows/ci.yml)
[![CodeQL](https://github.com/ndriyo/Tidy/actions/workflows/github-code-scanning/codeql/badge.svg)](https://github.com/ndriyo/Tidy/actions/workflows/github-code-scanning/codeql)
[![Release build](https://img.shields.io/github/actions/workflow/status/ndriyo/Tidy/release.yml?label=release%20build)](https://github.com/ndriyo/Tidy/actions/workflows/release.yml)
[![Signed & notarized](https://img.shields.io/badge/Apple-signed%20%26%20notarized-black?logo=apple)](https://github.com/ndriyo/Tidy/actions/workflows/release.yml)
[![Latest release](https://img.shields.io/github/v/release/ndriyo/Tidy?sort=semver)](https://github.com/ndriyo/Tidy/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/ndriyo/Tidy/total)](https://github.com/ndriyo/Tidy/releases)
<br>
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue?logo=apple)
![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/ndriyo/Tidy/badge)](https://scorecard.dev/viewer/?uri=github.com/ndriyo/Tidy)

A free, open-source storage cleaner for macOS. Tidy finds things that are safe to remove (caches, logs, old developer leftovers), shows you exactly what and how much, and only acts on what you approve.

- Native SwiftUI app, macOS 14+
- Fully offline: no network access, no accounts, **no telemetry**
- Rules are plain JSON files, so the catalog is easy to audit and extend
- Always clear: every item says whether it is moved to the Trash (restore from Finder) or removed for good. Regenerating caches and logs are removed for good; your own files go to the Trash
- MIT licensed

## Download

Get the latest `Tidy-<version>.dmg` from [Releases](https://github.com/ndriyo/Tidy/releases), open it and drag Tidy onto the Applications folder. Release builds are signed with a Developer ID and notarized by Apple, so they open without Gatekeeper warnings.

### Verify a download

Every release file is built by the [Release workflow](.github/workflows/release.yml) on GitHub and carries a signed [build provenance attestation](https://docs.github.com/actions/security-for-github-actions/using-artifact-attestations) (from 0.1.3 on). To check that a file came from this repository and was not altered:

```sh
gh attestation verify Tidy-<version>.dmg --repo ndriyo/Tidy
spctl -a -vv -t open --context context:primary-signature Tidy-<version>.dmg   # Apple notarization
```

The SHA-256 of each file is listed in the release notes.

## Status

Early release (v0.1.x). See [CHANGELOG.md](CHANGELOG.md) for what changed in each version. What works today:

- Guided Home, Review and Done flow with a storage ring, category cards, search and sort
- 25 cleanup rules plus automatic discovery of large files and `node_modules` folders
- A detail sheet that lists what is inside each item before you remove it (with Quick Look and Reveal in Finder)
- Clear labels on every item (moved to the Trash, or removed for good) and a read-only history of past cleanups
- Dry-run mode, a safety guard around every deletion, a menu-bar item, onboarding, light and dark mode

Not yet implemented: unused-app detection, auto-update, and translations beyond English. Contributions welcome, see [CONTRIBUTING.md](CONTRIBUTING.md).

## Screenshots

| Home | Review |
|---|---|
| ![Home](docs/images/home.png) | ![Review](docs/images/review.png) |

| Done | Dark mode |
|---|---|
| ![Done](docs/images/done.png) | ![Review in dark mode](docs/images/review-dark.png) |

_Screenshots use demo data._

## What Tidy cleans

Defined entirely by the rule catalog in `Sources/TidyCore/Resources/rules/`. Categories: caches, logs, trash, downloads, large files, apps, developer tools (e.g. package-manager and build caches), mail attachments, and backups.

Each rule has a risk level:

| Risk | Meaning | Default |
|------|---------|---------|
| `safe` | Regenerates automatically | Preselected |
| `checkFirst` | Your own files (e.g. Downloads) | Never preselected |
| `careful` | May lose data | Hidden under "Advanced" |

## What Tidy never touches

- `/System`, `/usr`, `/bin`, `/sbin`, and other OS locations
- Your whole `~/Library` (only specific, named subfolders via rules)
- Documents, Desktop, Photos, iCloud Drive, or other personal data, unless you explicitly select them from a `checkFirst` rule
- Anything outside the paths declared by a rule

See [docs/SAFETY.md](docs/SAFETY.md) for the deny list and policies. Tidy is not a guarantee: deleting caches can slow the next launch of an app, and you are responsible for what you confirm. No warranty (see LICENSE).

## Privacy

Tidy makes no network connections, collects no analytics and sends nothing anywhere. Scanning reads file sizes only.

## Build from source

You only need the Xcode **Command Line Tools** (`xcode-select --install`), not full Xcode.

```sh
swift build            # debug build
swift test             # run tests
swift run Tidy         # launch from the terminal

Scripts/make-icon.sh   # rebuild Scripts/AppIcon.icns from Scripts/icon/AppIcon-1024.png
Scripts/build-app.sh   # produces dist/Tidy.app, Tidy-<version>.dmg and .zip
```

`build-app.sh` builds a universal (arm64 + x86_64) binary when possible, ad-hoc signs it with hardened runtime, and bundles the rules resource bundle in `Contents/Resources`. For Developer ID signing and notarization:

```sh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE=my-notary-profile Scripts/build-app.sh
```

Instead of `NOTARY_PROFILE` you can pass `APPLE_ID`, `APPLE_TEAM_ID` and `APPLE_APP_PASSWORD` (an app-specific password). An ad-hoc signed build will trigger Gatekeeper; right-click the app and choose Open the first time.

### Releasing

1. Bump `VERSION` and merge to `main`.
2. Push a matching tag: `git tag v0.2.0 && git push origin v0.2.0`.
3. The [Release workflow](.github/workflows/release.yml) runs the tests, builds a universal app, signs and notarizes it, and attaches `Tidy-<version>.dmg` and `.zip` to the GitHub release for that tag. The secrets it needs are listed at the top of the workflow file.

## Adding a rule

Drop a JSON file in `Sources/TidyCore/Resources/rules/` and add a test. Full guide: [docs/ADDING_RULES.md](docs/ADDING_RULES.md). See also [CONTRIBUTING.md](CONTRIBUTING.md).

## Roadmap

- Large and old file finder
- Duplicate finder
- Leftover files from uninstalled apps
- Scheduled reminders
- Localization
- Auto-update

## License

MIT, see [LICENSE](LICENSE).
