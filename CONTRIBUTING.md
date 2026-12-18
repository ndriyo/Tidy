# Contributing

Thanks for helping. Tidy needs only the Xcode Command Line Tools.

```sh
swift build
swift test
swift format -i -r Sources Tests   # format before committing
```

Optional, so `git blame` skips bulk formatting commits:

```sh
git config blame.ignoreRevsFile .git-blame-ignore-revs
```

## Pull requests

- Keep changes focused; one rule or feature per PR.
- Add or update tests. CI builds with warnings treated as errors, runs `swift test` with coverage (see the job summary), and checks formatting with `swift format lint --strict`.
- New rules: read [docs/ADDING_RULES.md](docs/ADDING_RULES.md) and [docs/SAFETY.md](docs/SAFETY.md), and complete the PR checklist.
- When in doubt about safety, choose the more conservative risk level or leave the rule out.
- Be kind: see [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

By contributing you agree your work is licensed under the MIT License.
