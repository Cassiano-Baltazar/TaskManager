import { HttpClient, provideHttpClient, withInterceptors } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { Router } from '@angular/router';
import { API_BASE_URL } from '../api/api-url';
import { authInterceptor } from './auth.interceptor';
import { SessionStore } from './session.store';
import { API, UNAUTHORIZED, loginResponse } from './testing';

describe('authInterceptor', () => {
  let client: HttpClient;
  let store: SessionStore;
  let http: HttpTestingController;
  const navigate = vi.fn();
  const tasks = `${API}/tasks`;
  const refresh = `${API}/auth/refresh`;

  beforeEach(() => {
    navigate.mockReset();
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(withInterceptors([authInterceptor])),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: API },
        { provide: Router, useValue: { navigateByUrl: navigate } },
      ],
    });
    client = TestBed.inject(HttpClient);
    store = TestBed.inject(SessionStore);
    http = TestBed.inject(HttpTestingController);
    store.start(loginResponse());
  });

  afterEach(() => http.verify());

  const spies = () => ({ next: vi.fn(), error: vi.fn() });
  const bearer = (token: string) => `Bearer ${token}`;
  const pending = (url: string) => http.expectOne(url);

  it('adds the access token to API requests', () => {
    client.get(tasks).subscribe();
    const request = pending(tasks);

    expect(request.request.headers.get('Authorization')).toBe(bearer('access-1'));
    request.flush([]);
  });

  it.each([
    'http://elsewhere.test/TaskManagerAPI/v1/tasks',
    'http://api.test/TaskManagerAPI/v1evil/tasks',
    'http://api.test/TaskManagerAPI/swagger',
    'http://api.test/TaskManagerAPI/v1/../other',
    `${API}/auth/login`,
    `${API}/auth/refresh`,
    `${API}/auth/logout`,
  ])('never sends the token to %s', (url) => {
    client.post(url, {}).subscribe({ error: () => undefined });
    const request = http.expectOne(url);

    expect(request.request.headers.has('Authorization')).toBe(false);
    request.flush(null, UNAUTHORIZED);
  });

  it('refreshes once for parallel 401s and repeats each request once', () => {
    const first = spies();
    const second = spies();
    client.get(`${tasks}/1`).subscribe(first);
    client.get(`${tasks}/2`).subscribe(second);
    pending(`${tasks}/1`).flush(null, UNAUTHORIZED);
    pending(`${tasks}/2`).flush(null, UNAUTHORIZED);

    pending(refresh).flush({ token: 'access-2' });

    for (const id of [1, 2]) {
      const retry = pending(`${tasks}/${id}`);
      expect(retry.request.headers.get('Authorization')).toBe(bearer('access-2'));
      retry.flush({ id });
    }
    expect(first.next).toHaveBeenCalledWith({ id: 1 });
    expect(second.next).toHaveBeenCalledWith({ id: 2 });
  });

  it('repeats with a newer token of the same session without another refresh', () => {
    client.get(tasks).subscribe();
    const stale = pending(tasks);
    store.renew(store.current()!.id, 'access-2');

    stale.flush(null, UNAUTHORIZED);

    const retry = pending(tasks);
    expect(retry.request.headers.get('Authorization')).toBe(bearer('access-2'));
    retry.flush([]);
  });

  it('ends the session on a second 401 without another refresh', () => {
    const result = spies();
    client.get(tasks).subscribe(result);
    pending(tasks).flush(null, UNAUTHORIZED);
    pending(refresh).flush({ token: 'access-2' });

    pending(tasks).flush(null, UNAUTHORIZED);

    expect(store.current()).toBeNull();
    expect(store.expired()).toBe(true);
    expect(result.error).not.toHaveBeenCalled();
  });

  it('drops the waiting requests when the refresh is refused', () => {
    const result = spies();
    client.get(tasks).subscribe(result);
    pending(tasks).flush(null, UNAUTHORIZED);

    pending(refresh).flush(null, UNAUTHORIZED);

    expect(result.next).not.toHaveBeenCalled();
    expect(result.error).not.toHaveBeenCalled();
    expect(navigate).toHaveBeenCalledWith('/login');
  });

  it('fails the request with the network error of the refresh and keeps the session', () => {
    const result = spies();
    client.get(tasks).subscribe(result);
    pending(tasks).flush(null, UNAUTHORIZED);

    pending(refresh).error(new ProgressEvent('error'));

    expect(result.error.mock.calls[0][0].status).toBe(0);
    expect(store.current()!.accessToken).toBe('access-1');
  });

  it('passes other errors through without a refresh', () => {
    const result = spies();
    client.get(tasks).subscribe(result);

    pending(tasks).flush(null, { status: 409, statusText: 'Conflict' });

    expect(result.error.mock.calls[0][0].status).toBe(409);
  });

  it.each([
    ['success', { status: 200, statusText: 'OK' }],
    ['401', UNAUTHORIZED],
    ['500', { status: 500, statusText: 'x' }],
  ])('ignores a late %s answer of the session of another user', (_name, answer) => {
    const result = spies();
    client.get(tasks).subscribe(result);
    const late = pending(tasks);
    store.end('signedOut');
    store.start(loginResponse('other-user', 'user1'));

    late.flush([], answer);

    expect(result.next).not.toHaveBeenCalled();
    expect(result.error).not.toHaveBeenCalled();
    expect(store.current()!.accessToken).toBe('other-user');
  });

  it('does not repeat a request whose session ended while it waited for the refresh', () => {
    client.get(tasks).subscribe();
    pending(tasks).flush(null, UNAUTHORIZED);
    const late = pending(refresh);
    store.end('signedOut');
    store.start(loginResponse('other-user', 'user1'));

    late.flush({ token: 'stale' });

    http.expectNone(tasks);
  });
});
