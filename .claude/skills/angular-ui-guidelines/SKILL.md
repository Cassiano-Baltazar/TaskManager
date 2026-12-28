---
name: angular-ui-guidelines
description: How to build the TaskManager Angular client: structure, MVC split, state with signals, HTTP and auth, forms, tests. Use when writing or reviewing Frontend/Web/.
---

# Angular guidelines

## Structure
```
Frontend/Web/src/app/
  core/       auth (AuthService, authGuard, auth.interceptor), api config, error handling
  shared/     UI components from the design system (button, chip, dialog, empty state...)
  features/
    tasks/    task-list (page), task-form (dialog / page), tasks.facade.ts (signals state), task.service.ts, task.model.ts
    login/
```
- Latest stable Angular, standalone components, lazy routes, `ChangeDetectionStrategy.OnPush`.
- **MVC:** components = view; `*.facade.ts` = controller (state as signals, commands, calls the service);
  `*.service.ts` = the only place with `HttpClient`; `*.model.ts` = types and enums from `api-contract`.
- Auth: token kept in memory by `AuthService` (sessionStorage only if the architect decides), interceptor adds Bearer,
  401 → refresh once and repeat the request; a failed refresh ends the session (`api-contract`, section 2.5).
- Reactive forms with the same validation rules as the API; show the API's field errors.
- Styling with the design tokens (`design-system`); responsive down to 390 px.
- Tests (Jest / Karma / Vitest, whatever the project uses) for services, facade, guard, interceptor; Playwright e2e in
  `Frontend/Web/e2e/`.
- Commands: `npm run lint`, `npm test`, `npm run build`. Don't run `npm audit fix --force`.
