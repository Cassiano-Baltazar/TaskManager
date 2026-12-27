# 0009 - Automatic checks on pull requests, web client only

- **Status:** Accepted
- **Date:** 2026-12-27
- **Decided by:** user (scope)

## Context
Every change reaches `main` through a pull request (decision 0004), but the checks only ran on the developer's machine.
GitHub Actions can run them on each pull request and show the result in the repository.

## Decision
- `.github/workflows/web.yml` runs lint, unit tests and the production build of the Angular client on every pull request
  and on every push to `main`.
- It has read-only access to the repository, uses no secrets, and pins the actions by commit.
- The API and the FMX client are **not** built on GitHub. Their builds and tests stay local.

## Rejected alternatives
- **Build the Delphi projects in a container image:** it needs a private image of 13.7 GB with a licensed Delphi, used
  from a public repository.
- **API integration tests and Playwright tests on GitHub:** both need the compiled API.

## Consequences
- A green check says nothing about the Delphi code: run its tests locally before a pull request that changes it.
- The workflow also runs when only Delphi files change. It is short, and a check that always reports can be made required.
