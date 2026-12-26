# 0006 - 8-hour session with a 60-minute token refresh

- **Status:** Accepted
- **Date:** 2026-12-26
- **Decided by:** user (session length and refresh); architect (how it works)

## Context
With only a 60-minute JWT (decision 0003), the user would sign in again every hour and could lose an unsaved edit. The
user wants a session of 8 hours, a working day, with a refresh every 60 minutes.

## Decision
- The JWT access token lasts **60 minutes** and is renewed without the user noticing. The session ends **8 hours after
  the login**; renewal does not extend it, and no access token outlives it. Then the user signs in again.
- Login also returns an opaque random **refresh token**. `POST /auth/refresh` renews; `POST /auth/logout` ends the
  session.
- The database keeps only the SHA-256 hash of the refresh token, with the user and the end of the session. Access tokens
  stay stateless.
- The refresh token is **not rotated**.
- Clients renew when a request gets a 401, not by a timer. Both tokens stay in memory only.

Details: `docs/api-contract.md`, sections 2.2 to 2.6 and 8.

## Rejected alternatives
- **One access token of 8 hours:** simplest, but it cannot be revoked, so a sign-out would leave it valid all day.
- **Session extended by use:** it could last forever; the user asked for a working day.
- **Refresh token rotation:** detects a stolen token, but only at the next renewal, and needs a grace period and extra
  state so that parallel requests or a lost response do not sign the user out. Not worth it for a token that lives at
  most 8 hours in memory. To be reviewed if tokens are ever saved on the device or the session gets longer.
- **Refresh token in an `HttpOnly` cookie:** the web page would survive F5, but it needs CSRF protection and CORS with
  credentials, and FMX would work differently.
- **Renewal by a timer:** depends on the clock of the device, and still needs the 401 case.

## Consequences
- One more table (`USER_SESSION`), and one database read per renewal.
- A stolen refresh token works until sign-out or the end of the 8 hours, and its use is not detected.
- After a sign-out, a copied access token still works for up to 60 minutes.
- F5 in Angular, or restarting the FMX app, still asks for a login.
