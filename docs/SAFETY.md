# Safety

Tidy removes files, so it is deliberately conservative.

## Deny list

Regardless of what a rule says, the cleaner refuses to act on:

- Exact paths (never removed as a whole): `/`, `/Library`, `/Applications`, the home folder, `~/Library`, `~/Documents`, `~/Desktop`, `~/Pictures`, `~/Music`, `~/Movies`
- Whole trees: `/System`, `/usr`, `/bin`, `/sbin`, `/private/var/db`, `~/Library/CloudStorage`, `~/Library/Mobile Documents` (iCloud Drive), `~/Library/Keychains`
- Paths that resolve (through symlinks) into any of the above

(The authoritative list lives in `Sources/TidyCore/SafetyGuard.swift`.)

Rule paths are resolved and checked against the deny list after expansion, not just as written.

## Trash-first

Default action is moving to the Trash; the user can put items back from the Trash in Finder. Tidy has no in-app Undo, because permanently deleted items (regenerating caches, an emptied Trash) can never be restored and an Undo button would over-promise. Permanent `delete` is limited to regenerating caches; `emptyTrash` is only run when the user selects it.

## Dry-run

A scan only measures sizes. The Review screen lists exactly what will be removed before anything happens, and a dry-run mode reports what would be removed without changing anything.

## Other protections

- `checkFirst` and `careful` items are never preselected.
- Rules with `requiresQuit` are skipped while that app is running.
- `command` actions run a fixed executable with fixed arguments, never through a shell.
- No network access and no telemetry.

Found a safety problem? See [SECURITY.md](../SECURITY.md).
