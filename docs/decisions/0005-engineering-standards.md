# 0005 - MVC, SOLID, Clean Code and English code

- **Status:** Accepted
- **Date:** 2026-12-26
- **Decided by:** user

## Decision
All code follows **MVC** (API layers; views / controllers / services in both clients), **SOLID**, **Clean Code**,
KISS / YAGNI and has tests, as detailed in `CLAUDE.md` ("Engineering standards"), so the code has real
maintainability. Code, comments and docs in English; commits and PRs in Portuguese.

## Consequences
`code-reviewer` checks the standards on every change and blocks layer violations, leaks and blocked UI threads.
