# 0002 - FMX client for Windows and Android

- **Status:** Accepted
- **Date:** 2026-12-26
- **Decided by:** user

## Decision
The FMX client targets **Windows (Win64)** and **Android (Android64)** from the same code.

## Consequences
Responsive layouts (desktop and phone), touch-friendly controls, no Windows-only units in the client, HTTP calls off
the UI thread, API address configurable (the phone reaches the API by the PC's LAN address, not `localhost`).
