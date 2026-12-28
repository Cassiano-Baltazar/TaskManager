# TaskManager web client

Angular client of the TaskManager API. Behaviour follows [the API contract](../../docs/api-contract.md) and the screens
follow [the design system](../../docs/design-system.md).

## Run

Needs Node 24 and the API running (see the [README of the repository](../../README.md)), with `http://localhost:4200` in
its allowed origins.

```
npm ci
npm start
```

Open `http://localhost:4200`. The address of the API is in `src/environments/environment.ts`
(default `http://localhost:9000/TaskManagerAPI/v1`).

## Production build

`npm run build` writes the site to `dist/task-manager-web/browser`. The address of the API is compiled in: the build
takes it from `src/environments/environment.ts`, so set it there before building. The host must answer every path with
`index.html`, allow its own origin in the API (`ALLOWED_ORIGINS`) and should send this header, with the origin of the
API in place of `<API origin>`:

```
Content-Security-Policy: default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self'; connect-src <API origin>; base-uri 'self'; form-action 'self'; frame-ancestors 'none'
```

`'unsafe-inline'` is needed for styles only: Angular adds the styles of each component to the page as it shows it.

## Checks

| Command | What |
|---|---|
| `npm run lint` | ESLint, and the types of the end-to-end tests |
| `npm test` | unit tests (Vitest) |
| `npm run build` | production build, in `dist/` |
| `npm run e2e` | Playwright on desktop and phone sizes, against the running API |

The end-to-end tests use the installed Microsoft Edge (nothing to download). They create their own tasks and delete
them at the end. Optional variables: `E2E_API_URL`, `E2E_USER`, `E2E_PASSWORD` (defaults: the local address and the
development user of the database script) and `E2E_SHOTS_DIR`, a folder to receive a screenshot of each screen.

## Structure

```
src/app/
  core/      session, interceptor, guards, API address and errors
  shared/    texts, dates, icons, dialog, banner, toast
  features/  login, tasks: *.facade.ts (screen logic), task.service.ts (HTTP), components (views)
src/styles/  design tokens and the shared look of controls
e2e/         Playwright
```

Tokens are kept in memory only: reloading the page asks for a new login.
