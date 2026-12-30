# TaskManager API contract

- **Status:** Accepted by the user on 2026-12-26; report (sections 4.8 and 4.9) added on 2026-12-28, decision 0012.
  Accepted on 2026-12-29, decision 0013: the period filter (section 4.1.1 and the parameters that lead to it)
- **Date:** 2026-12-26
- **Owner:** `taskmanager-architect`

This is the single source of truth for the Delphi Horse API, the Angular client and the Delphi clients (FMX and VCL). A
change is made here first, then in the API, then in the clients, in the same PR.

## 1. Overview

Base URL: `http://{host}:{port}/TaskManagerAPI/v1` (default port `9000`, from the API ini). The host is configurable in
every client; a phone uses the PC's LAN address.

| Method | Path | Auth | Success | Errors |
|---|---|---|---|---|
| POST | `/auth/login` | public | 200 | 400, 401, 500 |
| POST | `/auth/refresh` | public (refresh token in the body) | 200 | 400, 401, 500 |
| POST | `/auth/logout` | public (refresh token in the body) | 204 | 400, 500 |
| GET | `/health` | public | 200 | - |
| GET | `/tasks` | Bearer | 200 | 400, 401, 500 |
| GET | `/tasks/report` | Bearer | 200 (PDF) | 400, 401, 422, 500 |
| GET | `/tasks/{id}` | Bearer | 200 | 400, 401, 404, 500 |
| POST | `/tasks` | Bearer | 201 | 400, 401, 500 |
| PUT | `/tasks/{id}` | Bearer | 200 | 400, 401, 404, 500 |
| PATCH | `/tasks/{id}/status` | Bearer | 200 | 400, 401, 404, 409, 500 |
| DELETE | `/tasks/{id}` | Bearer | 204 | 400, 401, 404, 500 |
| GET | `/time-zones` | Bearer | 200 | 401, 500 |

Swagger is public and outside the base path, as today: `/TaskManagerAPI/swagger/index.html` and
`/TaskManagerAPI/swagger/index.json`.

Conventions:

- JSON in UTF-8, camelCase names. Requests with a body send `Content-Type: application/json`. The only answer that is not
  JSON is the PDF of `GET /tasks/report`; its errors are JSON like all others.
- A single resource is returned directly; a list has `data` plus the paging fields. Success is told by the HTTP status.
- On the Bearer endpoints, checks run in this order: token (401), input (400), existence (404), status rule (409) or
  report limit (422).
  One exception: malformed JSON is refused with 400 before the token is checked, because the JSON middleware runs first.
- Any endpoint answers 413 when the request declares a body above 1 MB, before every other check. 400 comes first only
  when the URL has unescaped control characters or is not valid UTF-8: `Request URL is not valid.`
- The API serves 100 connections at a time, idle ones included, and drops the ones above that without an HTTP answer.
  Clients treat a dropped connection as a network error.
- Tasks have no owner: every signed-in user sees and edits all tasks, as today.

## 2. Authentication

### 2.1 POST /auth/login

Request:

```json
{ "userName": "admin", "password": "<password>" }
```

| Field | Rule |
|---|---|
| `userName` | string, required, 1 to 100 characters after trim |
| `password` | string, required, 1 to 128 characters, not trimmed |

Response 200:

```json
{
  "token": "<jwt>",
  "expiresAt": "2026-12-26T18:30:00.000Z",
  "refreshToken": "<43 characters>",
  "sessionExpiresAt": "2026-12-27T01:30:00.000Z",
  "user": { "id": 1, "userName": "admin" }
}
```

- `expiresAt` is the end of the access token (60 minutes). `sessionExpiresAt` is the end of the session (8 hours). Both
  are informative: clients do not compare them with their own clock (section 2.5).
- Every login opens a new session, so a user can be signed in on several devices.
- Unknown user and wrong password give the same 401, `Invalid username or password.`. For an unknown user the API still
  verifies against a fixed dummy hash, so the response time does not reveal which names exist.
- The user name comparison follows the database collation (case-insensitive). The password is case-sensitive.
- The password, and its hash, never appear in a response or in a log.

### 2.2 Session and tokens

Decision 0006: a session lasts **8 hours** from the login, and the access token is renewed inside it without the user
noticing. Renewal never extends the session; after 8 hours the user signs in again.

| | Access token | Refresh token |
|---|---|---|
| What | signed JWT, **HS256** | 32 bytes from a cryptographic generator, in Base64url without padding (43 characters) |
| Lifetime | 60 minutes, never past the end of the session | the whole session |
| Sent | `Authorization: Bearer {token}` on every Bearer endpoint | body of `/auth/refresh` and `/auth/logout` only |
| Server side | stateless: signature and claims only, no database query | SHA-256 hash in `USER_SESSION` (section 8) |
| Client side | memory only | memory only |

Never put a token in the URL. `horse-jwt` also accepts a token from a cookie or from the query string, so a guard runs
before it and answers 401 unless the `Authorization` header starts with `Bearer `.

| Claim | Type | Value |
|---|---|---|
| `sub` | string | user id |
| `name` | string | user name |
| `iat` | number | issue time, Unix seconds UTC |
| `exp` | number | the earlier of `iat` + token lifetime and the end of the session |

- The API requires a valid signature, `sub` and `exp`. There is no clock tolerance.
- The session starts at the login time in whole seconds. Session and token times all come from the clock of the API, not
  of the database, so the two limits can be compared exactly.
- Both tokens are kept in memory only (decision 0003), so refreshing the web page (F5), opening another tab or restarting
  the app requires a new login. The session left behind expires by itself.
- Changing the JWT secret invalidates the access tokens, but clients renew them. To end every session, also delete the
  rows of `USER_SESSION`.

### 2.3 POST /auth/refresh

Returns a new access token for a session that is still open. The `Authorization` header is neither needed nor read.

```json
{ "refreshToken": "<43 characters>" }
```

Response 200:

```json
{
  "token": "<jwt>",
  "expiresAt": "2026-12-26T19:31:40.000Z",
  "sessionExpiresAt": "2026-12-27T01:30:00.000Z"
}
```

- `sessionExpiresAt` is always the value given at login. In the last hour of the session, `expiresAt` equals it.
- 400 if the body is invalid or `refreshToken` is missing. 401 if the token is unknown, signed out or expired: the three
  cases have the same answer.

**The refresh token is not rotated:** it stays the same for the whole session, and renewing only reads the database.

| Case | Result |
|---|---|
| Two refreshes at the same time | both get a valid access token |
| The response is lost | the client calls again; nothing was consumed |
| The refresh token is used again | normal until the session ends, so a stolen one is **not detected** |

That last row is the price. It is limited by the 8 hours, by the sign-out, and by keeping the token in memory. Rotation
would detect a copy only at the next renewal, and needs a grace period so that a lost response does not sign the user out.

### 2.4 POST /auth/logout

Ends the session: its row is deleted, so its refresh token stops working at once. Other sessions of the user continue.

```json
{ "refreshToken": "<43 characters>" }
```

- 204 without a body, also when the session is unknown, expired or already ended. 400 if the body is invalid or
  `refreshToken` is missing.
- It does not ask for an access token, so signing out also works after that token has expired.
- Access tokens stay stateless: a copy of one keeps working until its `exp`, at most 60 minutes.

### 2.5 401 behaviour and renewal in the clients

Every 401 carries `WWW-Authenticate: Bearer` and the error format of section 6.

| Where | Message | Client action |
|---|---|---|
| `POST /auth/login` | `Invalid username or password.` | stay on login, show the message. Never refresh |
| `POST /auth/refresh` | `Authentication required. Please sign in.` | end the session |
| any other endpoint | `Authentication required. Please sign in.` | refresh once, then repeat the request once |

A missing, malformed, expired or tampered token gives the same message. Clients decide by the endpoint, not by the text.

A client renews **when a request gets a 401**, not by a timer, so a wrong clock on a phone does no harm. Repeating is safe
for every method: a request refused with 401 changed nothing. In Angular this lives in the interceptor; in the Delphi clients, in the shared API
service, never in a view or controller.

1. Send the request with the current access token, and remember which token and which session it used.
2. On 401: if the client already holds a newer token of the same session, go to step 4. If a refresh is running, wait for
   it. Otherwise start one. So parallel requests share **one** refresh.
3. Result of the refresh, for every request waiting for it:

| Refresh result | Session | Waiting requests |
|---|---|---|
| 200 | store the new access token | go to step 4 |
| 401 (or 400) | **end it**: discard both tokens, go to login, show "session expired" | dropped, without their own error message |
| network error, 500 or anything else | keep it, with both tokens | fail with that error, as if it were their own. The next user action tries again |

4. Repeat the original request **once** with the new token. A second 401 ends the session as above; it never starts
   another refresh.

- The calls to `/auth/login`, `/auth/refresh` and `/auth/logout` carry no `Authorization` header and never start a refresh.
- **Sign out:** discard both tokens and go to login at once, then send `/auth/logout` in the background and ignore its
  result. Without network, the session ends at its 8-hour limit.
- An answer that arrives after its session ended (a refresh included) is ignored: it must not restore a token, nor be
  repeated with the token of the next user.

### 2.6 Configuration

In the ini next to the executable (not committed; a `*.example.ini` is):

| Section / key | Meaning | Default |
|---|---|---|
| `[JWT] SECRET` | signing key, random, at least 32 bytes | none (empty in the example ini): the API refuses to start if missing or shorter |
| `[JWT] EXPIRATION_MINUTES` | access token lifetime | `60` |
| `[SESSION] DURATION_MINUTES` | session length from the login, not extended by renewal | `480` |
| `[CORS] ALLOWED_ORIGINS` | comma-separated origins | `http://localhost:4200` |

The two durations are positive integers. A missing or empty key uses the default; with an invalid value the API refuses to start.

### 2.7 CORS (Angular)

| Header | Value |
|---|---|
| `Access-Control-Allow-Origin` | the request origin, if it is in `ALLOWED_ORIGINS`; otherwise the header is absent. Never `*` or `null` |
| `Vary` | `Origin` |
| `Access-Control-Allow-Methods` | `GET, POST, PUT, PATCH, DELETE, OPTIONS` |
| `Access-Control-Allow-Headers` | `Authorization, Content-Type` (listed by name: `*` does not cover `Authorization`) |
| `Access-Control-Allow-Credentials` | `false` (no cookies are used) |

A preflight `OPTIONS` answers 204 without a token, so CORS runs before authentication. The headers are also present on
error responses. FMX is not a browser and is not affected. `Vary: Origin` is always sent. A request without `Origin`, or
with `Origin: null` (a sandboxed page), is treated as not listed.

The API uses **its own small middleware** (about 15 lines) instead of `horse-cors`, which answers
`Access-Control-Allow-Origin: null` to origins that are not listed, sends no `Vary`, and exposes every header.

### 2.8 HTTP and HTTPS on Android

Android blocks plain (cleartext) HTTP by default for apps that target Android 9 (API 28) or later. The API itself speaks
plain HTTP, so:

| Build of the FMX client | Rule |
|---|---|
| Debug, on the LAN | cleartext explicitly allowed, for `http://{PC address}:9000` |
| Release | cleartext stays blocked: the server address must be `https://`, through a TLS proxy (section 10) with a certificate the phone trusts |

In Delphi this is one attribute in `AndroidManifest.template.xml`, in the `<application>` element. `%debuggable%` is
replaced by `true` in a Debug build and by `false` in a Release build, so one template serves both:

```xml
android:usesCleartextTraffic="%debuggable%"
```

The `INTERNET` permission is added by itself only in Debug; for Release it must be selected in the project options.
Windows has no such restriction.

## 3. Models

### 3.1 Task

| Field | Type | Null | Written by | Database column |
|---|---|---|---|---|
| `id` | integer (int64) | no | API | `ID_TASK` bigint |
| `description` | string, 1 to 100 | no | client | `DESCRIPTION` (100) |
| `priority` | integer, enum | no | client | `PRIORITY` smallint |
| `status` | integer, enum | no | `PATCH .../status` only | `STATUS` smallint |
| `created` | string, date-time | no | API | `CREATED` datetime |
| `finished` | string, date-time | yes | API | `FINISHED` datetime |

`finished` is always present and is JSON `null` when empty (today the API sends the text `"Null"`).

### 3.2 User

`id` (int64) and `userName` (string, up to 100). It is only returned by login.

### 3.3 Enumerations

| Value | Status | Priority |
|---|---|---|
| 0 | To do | Low |
| 1 | Doing | Medium |
| 2 | Done | High |

The API sends and receives the numbers; the labels belong to the clients. The exception is the report (section 4.8): the
API writes these labels in the PDF.

### 3.4 Status rules

A new task always starts as **To do**; it cannot be created as Doing or Done. The status then moves one step at a time,
forward or back, so To do never goes straight to Done:

| From \ To | To do | Doing | Done |
|---|---|---|---|
| **To do** | 409 | allowed (start) | 409 |
| **Doing** | allowed (**Move back**) | 409 | allowed (complete) |
| **Done** | 409 | allowed (reopen) | 409 |

| Event | `finished` |
|---|---|
| create | `null` |
| Doing to Done | current UTC time of the database server |
| Done to Doing | `null` |
| edit, or any other status change | unchanged |

- So `finished` has a value if, and only if, the status is Done.
- Asking for the current status is a 409. This keeps the original finish time if a client repeats the call.
- The check and the update are one atomic operation (for example `UPDATE ... WHERE ID_TASK = :id AND STATUS = :current`),
  so two clients cannot both apply a change from the same starting status.

### 3.5 Dates

- Every date is ISO 8601 in **UTC** with milliseconds and `Z`: `2026-12-26T17:30:00.000Z`. Clients convert to local time
  only to display it. In the report (section 4.8) the API converts them, to the zone asked for.
- The only dates in a request are the days of the period filter (section 4.1.1): `YYYY-MM-DD`, without a time. No request
  contains an instant.
- `CREATED` and `FINISHED` come from `GETUTCDATE()`. The old API stored local time and labelled it `Z`; those rows are not
  converted, the development database is recreated.

## 4. Task endpoints

All examples return this task unless shown otherwise:

```json
{
  "id": 42,
  "description": "Write the README",
  "priority": 1,
  "status": 0,
  "created": "2026-12-26T17:30:00.000Z",
  "finished": null
}
```

### 4.1 GET /tasks

All parameters are optional. Filters are combined with AND.

| Parameter | Type | Default | Rule |
|---|---|---|---|
| `search` | string | - | up to 100 characters after trim; finds the text anywhere in `description` |
| `status` | integer | - | one value: 0, 1 or 2 |
| `priority` | integer | - | one value: 0, 1 or 2 |
| `dateField` | string | `created` | `created` or `finished`: the date that the period looks at |
| `dateFrom` | string | - | first day of the period, `YYYY-MM-DD` |
| `dateTo` | string | - | last day of the period, included, `YYYY-MM-DD` |
| `timeZone` | string | `UTC` | the zone of those days: a name of `GET /time-zones` (section 4.9), written exactly as there |
| `sortBy` | string | `created` | `created`, `priority` or `description` |
| `sortDirection` | string | `desc` | `asc` or `desc` |
| `pageIndex` | integer | `1` | 1 to 1,000,000; the first page is **1** |
| `pageSize` | integer | `20` | 1 to 100 |

- `search` follows the database collation (case-insensitive, accent-sensitive). `%`, `_` and `[` match
  literally (for example with `CHARINDEX(:search, DESCRIPTION) > 0`, which needs no escaping).
- Values are percent-encoded. `+` in a query string is read as a space, so a client sends a plus sign as `%2B` (Angular
  `HttpParams` does not do it by itself).
- Tie-breaker: `id`, in the same direction as `sortDirection`, so paging is stable.
- `sortBy` is mapped to a column through a whitelist, never concatenated from the request.
- A page after the last one is not an error: 200, empty `data`, real totals.
- A known parameter with an invalid value gives 400. An empty value (`status=`) counts as not sent. Unknown parameters
  are ignored. Send names and values exactly as written here (lower / upper case included), each at most once.

`GET /tasks?search=readme&status=0&sortBy=priority&sortDirection=desc&pageIndex=1&pageSize=20` returns 200:

```json
{
  "data": [
    {
      "id": 42,
      "description": "Write the README",
      "priority": 1,
      "status": 0,
      "created": "2026-12-26T17:30:00.000Z",
      "finished": null
    }
  ],
  "pageIndex": 1,
  "pageSize": 20,
  "totalPages": 1,
  "totalResults": 1
}
```

`pageIndex` and `pageSize` repeat the values used. With no results, `data` is `[]` and both totals are `0`.

#### 4.1.1 Period

The tasks created, or finished, from one day to another. All that was finished in December, for someone in Brazil:
`GET /tasks?dateField=finished&dateFrom=2026-12-01&dateTo=2026-12-31&timeZone=America%2FSao_Paulo`.

- Both days are whole and included. Each is optional: with one, the period is open at the other end; with none there is no
  period, and `dateField` and `timeZone` change nothing (a wrong value is still a 400).
- **A day is a day of `timeZone`:** it goes from its first instant there to just before the first instant of the next
  day. So it can have 23 or 25 hours, and start at 01:00 where the clocks skip midnight.
- The API turns the days into UTC and compares `>=` the start of `dateFrom` and `<` the start of the day after
  `dateTo`. The column comes from a whitelist, the two instants are SQL parameters.
- `timeZone` does not change the answer of `GET /tasks`: its dates are always UTC (section 3.5).
- A task that is not finished never matches a period on `finished`. With `status=0` or `status=1` the result is empty,
  not an error.
- Days go from 2000-01-01 to 2099-12-31, inside what the `datetime` column holds. `dateTo` before `dateFrom` is a 400 on
  `dateTo`, given only when both are valid.
- There is no sort by finished date: `sortBy` is unchanged.

Clients:

- Send the four parameters only when at least one day is set, so all other requests stay as they were.
- Send a period only when its days are complete and valid by the rules above; until then the last valid period stays. A
  date field of a browser gives years such as `0002` while the user types.
- **Zone of the list and the board:** the one of the device, in which they already show the dates. They offer no choice and
  do not ask for `GET /time-zones`. If the device gives no name, or the API answers 400 with an error on `timeZone`, the
  client sends `UTC`, repeating the refused request once, and says on screen that the days are in UTC. It keeps using
  `UTC` until the app restarts.
- **Zone of the report:** the one chosen on its screen, for the days and for the dates printed.

### 4.2 GET /tasks/{id}

200 with the task. 404 if it does not exist.

### 4.3 POST /tasks

```json
{ "description": "Write the README", "priority": 1 }
```

201 with the created task. The status is always To do.

### 4.4 PUT /tasks/{id}

Same body and same rules as `POST`; both fields are required. 200 with the updated task.

- It does not change `status`, `created` or `finished`. A Done task can still be edited.
- If two clients edit the same task, the last one wins.

### 4.5 PATCH /tasks/{id}/status

```json
{ "status": 1 }
```

200 with the updated task. 409 if the change is not allowed (section 3.4). Example after completing a task
(`{ "status": 2 }`):

```json
{
  "id": 42,
  "description": "Write the README",
  "priority": 1,
  "status": 2,
  "created": "2026-12-26T17:30:00.000Z",
  "finished": "2026-12-27T09:15:42.123Z"
}
```

### 4.6 DELETE /tasks/{id}

204 without a body. The row is removed for good. Deleting it again gives 404. The confirmation is up to the client.

### 4.7 GET /health

200 with `{ "status": "ok" }`. It only says that the API is answering; it does not test the database.

### 4.8 GET /tasks/report

A PDF with every task that matches, without paging (decision 0012). Its content and look are in `docs/design-system.md`,
section 4.11.

| Parameter | Type | Default | Rule |
|---|---|---|---|
| `search`, `status`, `priority`, `dateField`, `dateFrom`, `dateTo`, `sortBy`, `sortDirection` | | | exactly as in section 4.1, tie-breaker included |
| `timeZone` | string | `UTC` | as in section 4.1; here it is also the zone of the dates printed |

`GET /tasks/report?status=2&sortBy=priority&sortDirection=desc&timeZone=America%2FSao_Paulo` returns 200 with the bytes of
the PDF and these headers:

| Header | Value |
|---|---|
| `Content-Type` | `application/pdf` |
| `Content-Disposition` | `inline; filename="tasks-20261228-1405.pdf"`, the generation time in the zone of the report |
| `Cache-Control` | `no-store` |

- **Limit: 1000 tasks.** Above it the answer is 422 (section 6) and no PDF; the report is never cut.
- No matching task is not an error: 200, with a PDF that says so.
- The rows, the totals and the check of the limit come from the same single read, so they always agree.
- `timeZone` applies to every date of the PDF. Each date gets the offset its zone had at that moment, daylight saving
  included. An empty value counts as not sent; an unknown name gives 400.
- The days of the period use the same zone and the same rules, so no row shows a date outside the period. Two
  historical exceptions: Volgograd on 1 January 2020, and Newfoundland on the autumn change days from 2000 to about 2010, when the clocks went back at 00:01.
- With a period, the filters line of the PDF gets one more part, after `Sort by` and before `Search`. Without one, the line
  is as before. The label is `Created` or `Finished`, and the days are written `d MMM yyyy`, with English month names:

| Period | Text |
|---|---|
| both days | `Finished: 1 Dec 2026 to 31 Dec 2026` |
| the same day twice | `Finished: 1 Dec 2026` |
| only `dateFrom` | `Finished: from 1 Dec 2026` |
| only `dateTo` | `Finished: up to 31 Dec 2026` |

- `pageIndex` and `pageSize` are unknown parameters here, so they are ignored.
- The user name in the PDF is the `name` claim of the access token.
- Sorting labels in the PDF: `Newest first`, `Oldest first`, `Priority: high to low`, `Priority: low to high`,
  `Description: A to Z`, `Description: Z to A`.
- Text typed by users is printed as it is, right-to-left text included. A character the font lacks, such as an emoji, shows
  as a box. Control characters, line separators and the invisible marks that change the direction of the text become
  spaces.
- Clients do not read `Content-Disposition`: each one names its own file. So CORS exposes no extra header.
- `report` is not an id: `PUT` and `DELETE` on this path get the plain text 405 of section 6.

### 4.9 GET /time-zones

The time zones that `timeZone` accepts, sorted by name, for the clients to offer. No parameters.

```json
{
  "data": [
    { "name": "America/Sao_Paulo", "offset": "-03:00" },
    { "name": "UTC", "offset": "+00:00" }
  ]
}
```

- `name` is an IANA name: the geographic ones (`Africa/` to `Pacific/`) that the Windows of the API knows, old spellings
  included (`Asia/Calcutta` and `Asia/Kolkata`), and `UTC`. About 480 entries.
- `offset` is the one at the moment of the request, `+HH:MM` or `-HH:MM`. It is only for display: a report uses the
  offset of each date.
- The report screen selects the zone of the device when the list has it, otherwise `UTC`, and says so. The list and the
  board do not use this endpoint (section 4.1.1).

## 5. Validation

| Input | Rule | Field message |
|---|---|---|
| `description` | required, not blank | `Description is required.` |
| `description` | at most 100 characters | `Description must be at most 100 characters.` |
| `description` | no control characters (below U+0020) | `Description must not contain control characters.` |
| `priority` (body) | required | `Priority is required.` |
| `priority` | 0, 1 or 2 | `Priority must be 0 (Low), 1 (Medium) or 2 (High).` |
| `status` (body) | required | `Status is required.` |
| `status` | 0, 1 or 2 | `Status must be 0 (To do), 1 (Doing) or 2 (Done).` |
| `userName` | required | `Username is required.` |
| `userName` | at most 100 characters | `Username must be at most 100 characters.` |
| `password` | required | `Password is required.` |
| `password` | at most 128 characters | `Password must be at most 128 characters.` |
| `refreshToken` | required | `Refresh token is required.` |
| `id` (path) | positive int64 | `Id must be a positive integer.` |
| `search` | at most 100 characters | `Search must be at most 100 characters.` |
| `sortBy` | whitelist | `Sort field must be created, priority or description.` |
| `sortDirection` | `asc`, `desc` | `Sort direction must be asc or desc.` |
| `pageIndex` | 1 to 1,000,000 | `Page index must be between 1 and 1000000.` |
| `pageSize` | 1 to 100 | `Page size must be between 1 and 100.` |
| `timeZone` | a name of `GET /time-zones` | `Time zone is not known.` |
| `dateField` | `created`, `finished` | `Date field must be created or finished.` |
| `dateFrom` | a real day, exactly `YYYY-MM-DD`, 2000-01-01 to 2099-12-31 | `Start date must be a valid date from 2000-01-01 to 2099-12-31.` |
| `dateTo` | the same | `End date must be a valid date from 2000-01-01 to 2099-12-31.` |
| `dateTo` | not before `dateFrom` | `End date must not be before the start date.` |

- `description` is trimmed before it is checked and saved. Length is counted in UTF-16 units, which is what Delphi
  `Length` and JavaScript `length` return.
- Types are strict: `"1"`, `1.5` and `true` are not valid integers. `null` counts as missing. A value of the wrong type
  gets the rule message of its field (for a string field, the "is required" message).
- A `refreshToken` that is text, but not a real token, is a 401, not a 400.
- Every invalid field is reported in the same response, one message per field.
- Unknown and read-only body fields (`id`, `status` in `POST` / `PUT`, `created`, `finished`) are ignored, so a client may
  send back a task it received.
- The API must read the body as a JSON object, not only through `TJson.JsonToObject`, which turns a missing `priority`
  into 0.
- Jhonson refuses malformed JSON only. With another content type the handler gets a nil body, and an array or `null`
  also reaches it, so the API itself checks that the body is a JSON object and answers 400 (section 6).

## 6. Errors

Every error written by the API has this format. `errors` is always present, and is empty when no field is to blame.
`message` is ready to be shown to the user. `field` is the JSON or parameter name.

**400**, validation:

```json
{
  "success": false,
  "message": "Validation failed.",
  "errors": [
    { "field": "description", "message": "Description is required." },
    { "field": "priority", "message": "Priority must be 0 (Low), 1 (Medium) or 2 (High)." }
  ]
}
```

**400**, body missing, malformed, not an object, or sent with another content type:

```json
{ "success": false, "message": "Request body must be a valid JSON object.", "errors": [] }
```

**401** (login has its own message, section 2.5):

```json
{ "success": false, "message": "Authentication required. Please sign in.", "errors": [] }
```

**404**:

```json
{ "success": false, "message": "Task not found.", "errors": [] }
```

**409** (labels of section 3.3; for the current status: `Task is already "Done".`):

```json
{ "success": false, "message": "Cannot change status from \"To do\" to \"Done\".", "errors": [] }
```

If other users change the status while the request runs, three times in a row, the message is
`The task is being changed by someone else. Please try again.`

**413**, a declared body above 1 MB:

```json
{ "success": false, "message": "Request body is too large.", "errors": [] }
```

**422**, a report with more than 1000 tasks:

```json
{
  "success": false,
  "message": "The report is limited to 1000 tasks. Use the search or the filters to narrow it down, and try again.",
  "errors": []
}
```

**500**, including a database failure. The details go to the log only:

```json
{ "success": false, "message": "An unexpected error occurred. Please try again.", "errors": [] }
```

An unknown path (404) or a wrong method on a known path (405) is answered by Horse in plain text. The clients never call
those, but they must not fail if an error body is not JSON: use the status and a generic message.

In the error callback of Jhonson, the error is sent as JSON text with `Content-Type: application/json`, not as an object.

**Logs:** the access log has only the time, address, method, status, duration and raw path (no query string): request and
response bodies would store passwords and tokens. The `Authorization` header, access
tokens, refresh tokens and their hashes are never logged, not even in part or in an error message.

## 7. Password storage

| Item | Value |
|---|---|
| Algorithm | PBKDF2 with HMAC-SHA-256 |
| Iterations | 600,000 (OWASP recommendation for this algorithm) |
| Salt | 16 bytes from a cryptographic generator, new for each user |
| Derived key | 32 bytes |
| Password bytes | UTF-8, no normalization |
| Format | `pbkdf2-sha256$<iterations>$<salt>$<hash>`, salt and hash in standard Base64 with padding |

- To verify: read the iterations and the salt from the stored text, derive again, compare all 32 bytes in constant time.
  A stored text in any other format (such as the old MD5) never matches.
- The text has **90 characters**, so it fits `USER_PASS varchar(100)`. No column change is needed. The comparison is
  done in Delphi, never in SQL (the collation may ignore case).
- Test vector (never a seed): password `password`, salt bytes `00 01 02 ... 0F`:

```
pbkdf2-sha256$600000$AAECAwQFBgcICQoLDA0ODw==$O8NxGOYlCT6bee0Ikw6nr3OJWRIz/dkt3fNpNx5g28A=
```

- Implementation: `BCryptDeriveKeyPBKDF2` and `BCryptGenRandom` from Windows `bcrypt.dll`. The API is a Windows service,
  so this adds no library.
- Seed users stay `admin` and `user1`, each with its own salt. Their development passwords are documented in the README.

## 8. Migration from the current API

| Today (Basic auth) | New |
|---|---|
| Basic credentials on every call | `POST /auth/login`, then Bearer; `POST /auth/refresh` and `POST /auth/logout` |
| `GET APIStatus/Check` | `GET /health` |
| `GET Task/Get` | `GET /tasks` |
| `GET Task/GetByID?ID=` | `GET /tasks/{id}` |
| `POST Task/Insert` | `POST /tasks` |
| `PUT Task/Update?ID=` | `PUT /tasks/{id}` (no longer changes the status) |
| `DELETE Task/Delete?ID=` | `DELETE /tasks/{id}` |
| `PUT Task/ChangeStatus?ID=&STATUS=` | `PATCH /tasks/{id}/status` |

The old routes and Basic auth are removed, not kept as aliases, so the old VCL client stopped working. The
user accepted this: it was unfinished. It was later replaced in `Frontend/VCL/` by a new VCL client on this contract
(decision 0010). Other differences:

- Names change from `IDTask`, `Description`... to `id`, `description`...
- A single task is no longer wrapped in a `data` array.
- A missing task gives 404 (today 400, or 200 with an empty list). Invalid input gives 400 (today often 500).
- Create answers 201 (today 200).

### Database changes

All of them are in `Sqlserver/Montreal_Test.sql`, except 5, which is in the API.

0. The database is created with the collation `Latin1_General_100_CI_AS`, the same on every server. The default one
   ignores case too, but gives emoji no weight, so a search would not find them.
1. `USERS.USER_NAME`: `UNIQUE` constraint (`USERS_USER_NAME_UK`). Login needs one user per name.
2. `TASK.DESCRIPTION`: `varchar(100)` to `nvarchar(100)`. Otherwise characters outside the code page are saved as `?`.
3. `TASK.PRIORITY` and `TASK.STATUS`: `CHECK` constraints, 0 to 2 (`TASK_PRIORITY_CK`, `TASK_STATUS_CK`).
4. Seed users: hashes in the format of section 7 instead of MD5.
5. `CREATED` and `FINISHED`: same type, now holding UTC.
6. New table `USER_SESSION`, one row per open session, created after `USERS`:

```sql
IF OBJECT_ID('dbo.USER_SESSION') IS NULL
	CREATE TABLE dbo.USER_SESSION (
		TOKEN_HASH char(64) NOT NULL,
		ID_USERS bigint NOT NULL,
		EXPIRES_AT datetime2(0) NOT NULL,
		CONSTRAINT USER_SESSION_PK PRIMARY KEY (TOKEN_HASH),
		CONSTRAINT USER_SESSION_USERS_FK FOREIGN KEY (ID_USERS) REFERENCES dbo.USERS (ID_USERS) ON DELETE CASCADE
	);
GO
```

| Column | Content |
|---|---|
| `TOKEN_HASH` | SHA-256 of the refresh token text, in lowercase hexadecimal |
| `ID_USERS` | the signed-in user; deleting the user ends the sessions |
| `EXPIRES_AT` | end of the session, UTC, set at login and never updated |

- Only the hash is stored, so a copy of the database gives no usable token. A plain SHA-256 is enough here: the token is
  random, not a password that can be guessed.
- A session is valid while its row exists and `EXPIRES_AT` is later than now. Logout deletes the row.
- **Cleanup:** each successful login first deletes all expired rows, of every user. No scheduled job is needed; an expired
  row left in the table is harmless, because it is never accepted.

The script skips tables that already exist, so a development database is recreated to receive these changes.

### Database password

The `sa` password was committed in two files:

| File | Change |
|---|---|
| `Sqlserver/docker-compose.yml` | reads `MSSQL_SA_PASSWORD` from `Sqlserver/.env` (ignored by git); a `Sqlserver/.env.example` with an empty value is committed. Done |
| `API/DAO/SQLServer.dfm` | deleted, with the connection parameters that were also compiled into the executable. The API reads them from `[DATABASE]` in its ini. Done |

- It must be a **new** password: the old one stays in the git history and counts as public. Never reuse it.
- SQL Server reads the variable only when it creates its data folder. To apply the new password, recreate
  `Sqlserver/data` (it deletes the database) or change it with `ALTER LOGIN`.

## 9. What was verified, and what is assumed

Checked on 2026-12-26 by reading the public source of each library at its latest commit, unless the table says otherwise.

| Verified | How |
|---|---|
| Horse has `PATCH` and path parameters, and answers unmatched routes in plain text | `horse` 95d29f0 |
| A preflight on a route without an `OPTIONS` handler reaches the middleware and answers 204 | run-time test |
| An expired or tampered token, algorithm `none`, and a missing `exp` or `sub` all give 401. A token in the query string is accepted without the guard of section 2.2, and refused with it | run-time test |
| Malformed JSON without a token gives 400. Another content type, an array and `null` reach the handler (section 5) | run-time test |
| The CORS middleware of section 2.7 works as described | run-time test, and the Angular client in Edge |
| `horse-jwt` accepts a custom error response; `exp` and `sub` are only required if configured; it skips the key length check, so the API must check the secret itself; it falls back to a cookie and the query string (section 2.2) | `horse-jwt` ae5bcbb |
| The `none` algorithm is refused and there is no clock tolerance by default | `delphi-jose-jwt` 14b1fe8 |
| `horse-cors` answers `null` to unlisted, `null` and missing origins, sends no `Vary` and adds `Access-Control-Expose-Headers: *`, so it is not used (section 2.7) | `horse-cors` fec4ba9 and run-time test |
| Jhonson and `handle-exception` accept a callback, needed for the error format | `jhonson` 375f9b1, `handle-exception` 5f8c99a |
| GBSwagger supports Bearer, `PATCH`, path parameters and public endpoints | `gbswagger` e7aa777 |
| All the libraries above, at these commits, compile and link together in Delphi 13 for Win64 | built in a small console program with `dcc64` 37.0. The run-time tests of this table used Win64 too |
| The Delphi 13 RTL has SHA-256 (`THashSHA2`) and Base64url (`TNetEncoding.Base64URL`), so refresh tokens need no library | RTL source in `Studio\37.0` |
| `android:usesCleartextTraffic="%debuggable%"` becomes `true` in Debug and `false` in Release, and `INTERNET` is added only in Debug (section 2.8) | ran the manifest task of the Delphi 13 build with the template of a 37.0 sample, and read `CodeGear.Common.Targets` |
| A Debug build of the FMX client reaches the API over `http://` | Android 14 and 16 emulators |
| The Delphi 13 RTL has no PBKDF2, but has HMAC-SHA-256 and `DateToISO8601` in the format used here | RTL source in `Studio\37.0` |
| The logs have no bodies, tokens or passwords; compressed responses are read by `THTTPClient`; 40 logins and 95 lists in parallel all succeed | integration tests and both reviews |
| The test vector, and about 125 ms per hash on this PC | computed with Windows CNG and with Node.js: same result |

Checked on 2026-12-28 for the report (sections 4.8 and 4.9), on Windows 11 with small programs outside the repository:

| Verified | How |
|---|---|
| Horse prefers `/tasks/report` over `/tasks/{id}`, whichever is registered first; `PUT` and `DELETE` on it give 405 | `horse` 95d29f0, run on 127.0.0.1 |
| Binary bytes sent with `Send(TBytes)` arrive intact, and `horse-compression` leaves them alone | same program |
| `mormot.ui.pdf` needs no printer and no desktop: 1000 rows took under 60 ms and gave about 95 KB in a window station that is not interactive, like that of a service | `mORMot2` 8b73f95, Win64 |
| 32 threads generating at the same time, 1280 reports of 1000 rows: no error, no leaked GDI handle | same program |
| Hebrew and Arabic come out in the right order and joined, with `UseUniscribe`; emoji, Chinese, Hindi and Thai come out as boxes with Arial | pages read by eye |
| With `NO_USE_PDFSECURITY` and `ZLIBRTL` defined, `mormot.ui.pdf` compiles for Win32 and Win64 without the binaries that mORMot2 distributes apart from its repository | compiled from a copy without them |
| `icu.dll` gives the IANA name of the zone of the machine, in 32 and 64 bits, but its rules are of 2021: 21 of 483 zones had a wrong offset in 2026. The rules of Win32, updated by Windows Update, had 7, through old name mappings (such as `America/Chihuahua` and `Asia/Almaty`), and lacked `Antarctica/Troll` | each zone compared with the 2026b data in Node.js |
| Edge blocks a tab opened 8 seconds after the click, and allows it after half a second | Playwright, with popup blocking on |
| `EL_SecureFileSharing` adds the `FileProvider`, with the cache folder, to the Android package, and no new permission | built the APK from a copy of the FMX client |
| Android opens the PDF through the `FileProvider`, and a phone without a viewer is told apart | the FMX client on the Android 14 emulator |

Checked on 2026-12-29 for the period filter (section 4.1.1), on Windows 11 with small programs outside the repository:

| Verified | How |
|---|---|
| `TzSpecificLocalTimeToSystemTimeEx`, given 00:00, returns the first instant of the day, also where midnight does not exist (Cairo, 24 Apr 2026) or happens twice (Havana, 1 Nov 2026). One exception: `Volgograd Standard Time` on 1 Jan 2020, an hour early | compared with a search over `SystemTimeToTzSpecificLocalTimeEx`, for the 141 zones of Windows and every day from 2015 to 2036 |
| With the days cut there, an instant is in the period exactly when its printed date is. Two historical exceptions: Volgograd on 1 Jan 2020, and Newfoundland on the autumn change days from 2000 to about 2010, when the clocks went back at 00:01 | the 483 zones of the list, 2015 to 2036: 194 million instants up to 3 hours around the start of each day |
| In 2026 and 2027, 8 of the 483 zones start some or all days at another instant than in the 2026b data (`America/Chihuahua`, `America/Ojinaga`, `America/Scoresbysund`, `America/Vancouver`, `Antarctica/Casey`, `Antarctica/Vostok`, `Asia/Almaty`, `Asia/Qostanay`): the rules or names of Windows are behind, for the printed dates too | `Intl` in Node.js |
| A period adds no measurable time to `GET /tasks`: the API reads the rules of the one zone from the registry of Windows (`TZI`), and the lookup itself takes 0.23 ms on Win64 and 0.34 ms on Win32. Reading every zone took about 30 ms more | median of 40 requests to the test host, empty database; the lookup timed directly |
| FireDAC sends the two bounds without rounding them across a stored `datetime` | integration tests with tasks finished at 23:59:59.997 and at 00:00:00.000, at both ends |
| A Windows set to UTC names its zone `Etc/UTC`, which the list of section 4.9 does not have | `icu.dll` |

| Assumed | Check when |
|---|---|
| The API generates reports as a real Windows service (session 0) as it does in the test above | installing the service |
| Android blocks cleartext in a Release build, for the HTTP client of Delphi too (Android documentation) | first Release build on a phone |

New library: `horse-jwt` (with `delphi-jose-jwt`), for the token. `Horse.BasicAuthentication` is removed, and `horse-cors`
is not added. For the report: `mORMot2` (`mormot.ui.pdf`), in the API only.

## 10. Out of scope

Refresh token rotation, revoking an access token before its `exp`, a list of open sessions, "sign out everywhere", roles,
user management, password change, task owners, login attempt limits (anyone who reaches the port can keep guessing
passwords), edit conflict detection. For the report: charts, CSV or Excel, e-mail. For the period: ready-made
periods such as "last 7 days", a period on both dates at once, times of day, sort by finished date.

HTTPS is not configured in the API: over plain HTTP the password and the tokens can be read on the network, so any use
outside a development network needs a TLS proxy in front of the API. The proxy must also limit the total time and the
body size of a request: the API drops a client that is silent for 15 seconds, not one that sends a byte at a time, and
memory for the declared size is reserved before the 413.
