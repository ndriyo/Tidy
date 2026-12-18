# Security Policy

Tidy deletes files, so bugs that could remove the wrong data are security issues.

## Reporting

Please do **not** open a public issue. Report vulnerabilities privately through GitHub: https://github.com/ndriyo/Tidy/security/advisories/new (Security tab, "Report a vulnerability"). Include the rule or code path, steps to reproduce, and impact.

## What to expect

- We acknowledge reports within 7 days and keep you updated on progress.
- We aim to release a fix within 30 days of confirming a vulnerability.
- We coordinate disclosure with you and publish a security advisory once a fix is released, no later than 90 days after the report.

Supported version: the latest release.

## Scope

Examples: a rule or path-handling bug that escapes the deny list, symlink traversal, command injection through rule data, or unsafe handling of the Trash.
