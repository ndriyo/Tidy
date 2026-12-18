# Adding a cleanup rule

Rules are JSON files in `Sources/TidyCore/Resources/rules/`. Each decodes into `Rule` (see `Sources/TidyCore/Models.swift`).

## Fields

| Field | Type | Description |
|-------|------|-------------|
| `id` | string | Unique, stable, kebab-case (e.g. `npm-cache`). |
| `title` | string | Short name shown in the UI. |
| `category` | string | One of `caches`, `logs`, `trash`, `downloads`, `largeFiles`, `apps`, `developer`, `mail`, `backups`. |
| `risk` | string | `safe` (regenerates, preselected), `checkFirst` (user files, never preselected), `careful` (may lose data, under Advanced). |
| `paths` | [string] | Paths to measure/remove. `~` expands to home; `*` globs allowed. May be `[]` for command-only rules. |
| `detectCommand` | string or omitted | Rule is only shown if `which <cmd>` succeeds (e.g. `npm`). |
| `action` | object | What to do; see below. |
| `summary` | string | One plain-language line. |
| `impact` | string | What the user will notice after removal. |
| `regenerates` | bool | Whether the data is rebuilt automatically. |
| `requiresQuit` | string or omitted | Bundle id of an app that must not be running (e.g. `com.apple.Safari`). |

Optional fields (`detectCommand`, `requiresQuit`) are `String?`, so omit the key or use `null`.

## `action` encoding

`ActionKind` is an enum with associated values and synthesized `Codable`. Swift encodes each case as a single-key object, with the case name as key. Cases with no payload get an empty object; unlabeled associated values are keyed `_0`, `_1`, ...

```json
{ "trash": {} }
{ "delete": {} }
{ "emptyTrash": {} }
{ "command": { "_0": "npm", "_1": ["cache", "clean", "--force"] } }
```

This is derived from Swift's synthesized conformance. This matches the existing rules in `Sources/TidyCore/Resources/rules/` (e.g. `"delete": {}` in `apps.json`). `command` is derived from synthesis; check it against a rule that uses it.

## Example

```json
{
  "id": "npm-cache",
  "title": "npm cache",
  "category": "developer",
  "risk": "safe",
  "paths": ["~/.npm/_cacache"],
  "detectCommand": "npm",
  "action": { "command": { "_0": "npm", "_1": ["cache", "clean", "--force"] } },
  "summary": "Downloaded package tarballs cached by npm.",
  "impact": "Next install re-downloads packages.",
  "regenerates": true
}
```

## Safety checklist

- Never `/System`, `/usr`, `/bin`, `/sbin`, `/Applications` wholesale, or `/Library` wholesale.
- Never all of `~/Library`; target a specific subfolder.
- Never `~`, `~/Documents`, `~/Desktop`, `~/Pictures`, or iCloud Drive, unless `risk` is `checkFirst`.
- User-owned files (Downloads, large files) must be `checkFirst` and use `trash`.
- Use `delete` only for caches that regenerate (`regenerates: true`).
- Avoid broad globs; a `*` must sit under a specific, named parent.
- Set `requiresQuit` if deleting while the app runs could corrupt data.
- Prefer a vendor's own clean command (`command`) when one exists.
- Explain `impact` honestly, including slower first launch.

## Testing

```sh
swift test
```

Add or extend a test in `Tests/TidyCoreTests` that loads the catalog and checks your rule decodes, has a unique id, passes the deny-list check, and (for `paths`) resolves in a temp-directory fixture rather than your real home folder. Then run the app and confirm the rule appears with a sensible size. Use the dry-run mode (see [SAFETY.md](SAFETY.md)) before a real clean.
