import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { Router } from '@angular/router';
import { API_BASE_URL } from '../api/api-url';
import { AuthService } from './auth.service';
import { SessionStore } from './session.store';
import { API, UNAUTHORIZED, loginResponse } from './testing';

describe('AuthService', () => {
  let auth: AuthService;
  let store: SessionStore;
  let http: HttpTestingController;
  const navigate = vi.fn();

  beforeEach(() => {
    navigate.mockReset();
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: API },
        { provide: Router, useValue: { navigateByUrl: navigate } },
      ],
    });
    auth = TestBed.inject(AuthService);
    store = TestBed.inject(SessionStore);
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => {
    http.verify();
    expect(localStorage.length + sessionStorage.length).toBe(0);
  });

  const signIn = () => {
    auth.login('admin', 'secret').subscribe();
    http.expectOne(`${API}/auth/login`).flush(loginResponse());
  };

  it('starts a session with the tokens of the login', () => {
    auth.login('admin', 'secret').subscribe();
    const request = http.expectOne(`${API}/auth/login`);
    expect(request.request.body).toEqual({ userName: 'admin', password: 'secret' });
    request.flush(loginResponse());

    expect(store.current()).toMatchObject({ accessToken: 'access-1', userName: 'admin' });
  });

  it('keeps no session after a refused login', () => {
    auth.login('admin', 'wrong').subscribe({ error: () => undefined });
    http.expectOne(`${API}/auth/login`).flush(null, UNAUTHORIZED);

    expect(store.current()).toBeNull();
  });

  it('signs out at once and tells the server in the background, ignoring its failure', () => {
    signIn();

    auth.signOut();

    expect(store.current()).toBeNull();
    expect(store.expired()).toBe(false);
    expect(navigate).toHaveBeenCalledWith('/login');
    const request = http.expectOne(`${API}/auth/logout`);
    expect(request.request.body).toEqual({ refreshToken: 'refresh-of-access-1' });
    request.error(new ProgressEvent('error'));
  });

  it('shares one refresh between callers and stores the new access token', () => {
    signIn();
    const id = store.current()!.id;
    const tokens: string[] = [];

    auth.renewAccessToken(id).subscribe((token) => tokens.push(token));
    auth.renewAccessToken(id).subscribe((token) => tokens.push(token));
    const request = http.expectOne(`${API}/auth/refresh`);
    expect(request.request.body).toEqual({ refreshToken: 'refresh-of-access-1' });
    request.flush({ token: 'access-2' });

    expect(tokens).toEqual(['access-2', 'access-2']);
    expect(store.current()!.accessToken).toBe('access-2');
  });

  it.each([400, 401])('ends the session silently when the refresh answers %i', (status) => {
    signIn();
    const next = vi.fn();
    const error = vi.fn();

    auth.renewAccessToken(store.current()!.id).subscribe({ next, error });
    http.expectOne(`${API}/auth/refresh`).flush(null, { status, statusText: 'x' });

    expect(next).not.toHaveBeenCalled();
    expect(error).not.toHaveBeenCalled();
    expect(store.current()).toBeNull();
    expect(store.expired()).toBe(true);
    expect(navigate).toHaveBeenCalledWith('/login');
  });

  it('keeps the session when the refresh fails for another reason, and tries again later', () => {
    signIn();
    const id = store.current()!.id;
    const error = vi.fn();

    auth.renewAccessToken(id).subscribe({ error });
    http.expectOne(`${API}/auth/refresh`).flush(null, { status: 500, statusText: 'x' });

    expect(error).toHaveBeenCalled();
    expect(store.current()).not.toBeNull();
    auth.renewAccessToken(id).subscribe();
    http.expectOne(`${API}/auth/refresh`).flush({ token: 'access-2' });
  });

  it('ignores a refresh answered after its session ended', () => {
    signIn();
    const next = vi.fn();
    auth.renewAccessToken(store.current()!.id).subscribe(next);
    const lateRefresh = http.expectOne(`${API}/auth/refresh`);

    auth.signOut();
    http.expectOne(`${API}/auth/logout`).flush(null);
    auth.login('user1', 'secret').subscribe();
    http.expectOne(`${API}/auth/login`).flush(loginResponse('other-user', 'user1'));
    lateRefresh.flush({ token: 'stale' });

    expect(next).not.toHaveBeenCalled();
    expect(store.current()!.accessToken).toBe('other-user');
  });

  it.each([401, 500])('ignores a late %i of the refresh of the previous user', (status) => {
    signIn();
    const next = vi.fn();
    const error = vi.fn();
    auth.renewAccessToken(store.current()!.id).subscribe({ next, error });
    const lateRefresh = http.expectOne(`${API}/auth/refresh`);
    auth.signOut();
    http.expectOne(`${API}/auth/logout`).flush(null);
    auth.login('user1', 'secret').subscribe();
    http.expectOne(`${API}/auth/login`).flush(loginResponse('other-user', 'user1'));
    navigate.mockClear();

    lateRefresh.flush(null, { status, statusText: 'x' });

    expect(next).not.toHaveBeenCalled();
    expect(error).not.toHaveBeenCalled();
    expect(navigate).not.toHaveBeenCalled();
    expect(store.current()!.accessToken).toBe('other-user');
    expect(store.expired()).toBe(false);
  });
});
