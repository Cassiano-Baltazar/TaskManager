import { TestBed } from '@angular/core/testing';
import {
  ActivatedRouteSnapshot,
  Router,
  RouterStateSnapshot,
  UrlTree,
  provideRouter,
} from '@angular/router';
import { authGuard, guestGuard } from './auth.guard';
import { SessionStore } from './session.store';
import { loginResponse } from './testing';

describe('route guards', () => {
  const run = (guard: typeof authGuard) =>
    TestBed.runInInjectionContext(() =>
      guard({} as ActivatedRouteSnapshot, {} as RouterStateSnapshot),
    );
  const urlOf = (result: unknown) => TestBed.inject(Router).serializeUrl(result as UrlTree);

  beforeEach(() => TestBed.configureTestingModule({ providers: [provideRouter([])] }));

  it('sends a visitor without a session to login', () => {
    expect(urlOf(run(authGuard))).toBe('/login');
    expect(run(guestGuard)).toBe(true);
  });

  it('lets a signed-in user in and away from login', () => {
    TestBed.inject(SessionStore).start(loginResponse());

    expect(run(authGuard)).toBe(true);
    expect(urlOf(run(guestGuard))).toBe('/tasks');
  });
});
