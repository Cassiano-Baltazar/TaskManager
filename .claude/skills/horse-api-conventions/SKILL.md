---
name: horse-api-conventions
description: Conventions of the TaskManager Horse API (layers, routing, responses, errors, Swagger, auth, FireDAC). Use when writing or reviewing code in API/.
---

# Horse API conventions

## Layers (MVC on the server)
| Layer | Folder | Does | Never |
|---|---|---|---|
| Route | `Route/` | registers routes and middlewares (Jhonson, compression, CORS, JWT, exception handler, logger) | business logic |
| Controller | `Control/` | reads params / body, calls one service method, writes the response; Swagger attributes | SQL, rules |
| Service | `Service/` | use case: orchestrates models / DAO, transactions | HTTP objects (`THorseRequest`) |
| Model | `Model/` | business rules and validation (status transitions, required fields, finished date) | SQL, HTTP |
| DAO | `DAO/` | SQL with FireDAC parameters, maps rows to entities | rules |
| Entity | `Entity/` | request / response DTOs matching `api-contract` | logic |
| Report | `Report/` | lays out and draws the PDF from the data the service gives it | SQL, HTTP, rules |

Depend on interfaces (`ITaskService`, `ITaskRepository`...) created by small factories, so services can be tested with
fakes in DUnitX.

## Responses and errors
- Success: the contract's shape (lists with `pageIndex`, `pageSize`, `totalPages`, `totalResults`).
- Errors: `{ "success": false, "message": "...", "errors": [{ "field": "...", "message": "..." }] }` with 400 (validation),
  401 (no / invalid token), 404 (not found), 409 (invalid status change), 500 (unexpected, logged, no stack to client).
- Raise typed exceptions (`EValidationError`, `ENotFound`...) in model / service; one handler maps them to HTTP.

## Threads and data
Horse runs each request in its own thread: one FireDAC connection per request (or a connection pool), never a shared
global connection or query. Parameters only, never concatenated SQL. Transactions for multi-step writes.

## Auth
`POST /auth/login` → JWT (decision 0003). JWT middleware on every route except login, refresh, logout, health and Swagger. Secret and
expiry from configuration. Passwords hashed with salt (PBKDF2 / bcrypt), compared in constant time.

## Swagger
GBSwagger attributes on every controller method, matching the contract (params, body class, responses).
