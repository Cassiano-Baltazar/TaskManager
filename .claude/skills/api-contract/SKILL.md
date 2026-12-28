---
name: api-contract
description: The TaskManager API contract, single source of truth for the API, the Angular client and the Delphi clients (FMX and VCL). Use before implementing or changing any endpoint, model or client call.
---

# API contract

The contract lives in **`docs/api-contract.md`** (owned by `taskmanager-architect`). Read it before any change that
crosses the API boundary. If it doesn't exist yet, the architect creates it from the current API
(`API/Control/TaskControl.pas`, `API/Entity/*`) and the decisions, then everyone follows it.

It must define:
- Base URL, versioning, auth (`POST /auth/login`, Bearer JWT, expiry, 401 behaviour).
- Each endpoint: method, path, query params, body, responses (with example JSON), error codes.
- Models: `Task` (id, description, priority, status, created, finished), `User` (no password ever returned).
- **Enumerations shared by all apps:** status (e.g. 0 = To do, 1 = Doing, 2 = Done) and priority (e.g. 0 = Low,
  1 = Medium, 2 = High), allowed status transitions, when `finished` is set / cleared.
- Paging, sorting and filter parameters; date format (ISO 8601 UTC).
- Error format (see `horse-api-conventions`).

## Rules
- A change to the contract is made in `docs/api-contract.md` **first**, then in the API, then in the clients, in the
  same feature / PR. The PR says what changed in the contract.
- Clients map JSON with typed models (Angular interfaces; Delphi classes / records) named as in the contract.
