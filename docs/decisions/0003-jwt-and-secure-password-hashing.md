# 0003 - JWT authentication and secure password hashing

- **Status:** Accepted
- **Date:** 2026-12-26
- **Decided by:** user

## Context
Today: Basic Auth on every call and passwords stored as unsalted MD5.

## Decision
`POST /auth/login` returns a **JWT** (short expiry); every other endpoint requires `Authorization: Bearer`. Passwords are
stored with a **salted, slow hash** (PBKDF2 or bcrypt). The JWT secret comes from configuration, never from code.

## Consequences
Seed users are recreated with secure hashes. Both clients keep the token in memory (Angular: interceptor; FMX: the
API service), handle 401 by going back to login, and never store the password.

Session length, token refresh and logout: see decision 0006. A 401 goes back to login only when the token cannot be
renewed.
