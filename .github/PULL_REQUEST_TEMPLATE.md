## What does this change?

## Testing
- [ ] `swift build` and `swift test` pass

## Safety checklist (for rule or cleaning-code changes)
- [ ] Does not touch `/System`, whole `~/Library`, or other deny-list paths
- [ ] User documents/files are `checkFirst`, never preselected, and use `trash`
- [ ] `delete` is used only for caches that regenerate
- [ ] Globs sit under a specific named parent
- [ ] `requiresQuit` set where needed; `impact` text is honest
- [ ] Tested against a temp-directory fixture, not my real home folder
