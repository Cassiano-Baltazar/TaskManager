import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { Router } from '@angular/router';
import { API_BASE_URL } from '../../core/api/api-url';
import { SessionStore } from '../../core/auth/session.store';
import { API, UNAUTHORIZED, loginResponse } from '../../core/auth/testing';
import { ToastService } from '../../shared/toast/toast.service';
import { UI_TEXTS } from '../../shared/ui-texts';
import { LoginFacade } from './login.facade';

describe('LoginFacade', () => {
  let http: HttpTestingController;
  const navigate = vi.fn();
  const url = `${API}/auth/login`;

  beforeEach(() => {
    navigate.mockReset().mockResolvedValue(true);
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: API },
        { provide: Router, useValue: { navigateByUrl: navigate } },
        LoginFacade,
      ],
    });
    http = TestBed.inject(HttpTestingController);
  });

  afterEach(() => http.verify());

  const filled = () => {
    const facade = TestBed.inject(LoginFacade);
    facade.form.setValue({ userName: ' admin ', password: ' secret ' });
    return facade;
  };

  it('asks for both fields and focuses the first invalid one', () => {
    const facade = TestBed.inject(LoginFacade);

    facade.submit();

    expect(facade.fieldError('userName')).toBe(UI_TEXTS['validation.username']);
    expect(facade.fieldError('password')).toBe(UI_TEXTS['validation.password']);
    expect(facade.focusRequest()).toEqual({ field: 'userName' });
  });

  it('signs in once, trimming only the username, and opens the list', () => {
    const facade = filled();

    facade.submit();
    facade.submit();

    expect(facade.loading()).toBe(true);
    expect(facade.form.disabled).toBe(true);
    const request = http.expectOne(url);
    expect(request.request.body).toEqual({ userName: 'admin', password: ' secret ' });
    request.flush(loginResponse());
    expect(navigate).toHaveBeenCalledWith('/tasks');
  });

  it('clears the password and focuses it after wrong credentials', () => {
    const facade = filled();
    facade.submit();

    http
      .expectOne(url)
      .flush({ message: 'Invalid username or password.', errors: [] }, UNAUTHORIZED);

    expect(facade.banner()).toEqual({ kind: 'error', text: 'Invalid username or password.' });
    expect(facade.form.controls.password.value).toBe('');
    expect(facade.fieldError('password')).toBeNull();
    expect(facade.focusRequest()).toEqual({ field: 'password' });
    expect(facade.form.enabled).toBe(true);
  });

  it('keeps what was typed after a network error', () => {
    const facade = filled();
    facade.submit();

    http.expectOne(url).error(new ProgressEvent('error'));

    expect(facade.banner()).toEqual({ kind: 'error', text: UI_TEXTS['error.network'] });
    expect(facade.form.controls.password.value).toBe(' secret ');
    expect(facade.focusRequest()).toEqual({ field: 'password' });
  });

  it('shows the field errors of the API', () => {
    const facade = filled();
    facade.submit();

    http.expectOne(url).flush(
      {
        message: 'Validation failed.',
        errors: [{ field: 'userName', message: 'Username is required.' }],
      },
      { status: 400, statusText: 'x' },
    );

    expect(facade.fieldError('userName')).toBe('Username is required.');
    expect(facade.banner()).toBeNull();
  });

  it('warns that the session expired and drops any toast', () => {
    const store = TestBed.inject(SessionStore);
    store.start(loginResponse());
    store.end('expired');
    TestBed.inject(ToastService).error('old');

    const facade = TestBed.inject(LoginFacade);

    expect(facade.banner()).toEqual({ kind: 'warning', text: UI_TEXTS['login.sessionExpired'] });
    expect(TestBed.inject(ToastService).toast()).toBeNull();
  });

  it('shows no banner after signing out', () => {
    const store = TestBed.inject(SessionStore);
    store.start(loginResponse());
    store.end('signedOut');

    expect(TestBed.inject(LoginFacade).banner()).toBeNull();
  });

  it('falls back to its own text for a refused login without a readable body', () => {
    const facade = filled();
    facade.submit();

    http.expectOne(url).flush('Unauthorized', UNAUTHORIZED);

    expect(facade.banner()).toEqual({ kind: 'error', text: UI_TEXTS['login.invalid'] });
  });

  it('can be used again when the list cannot be opened', async () => {
    navigate.mockRejectedValue(new Error('chunk not downloaded'));
    const facade = filled();
    facade.submit();

    http.expectOne(url).flush(loginResponse());
    await Promise.resolve();
    await Promise.resolve();

    expect(facade.loading()).toBe(false);
    expect(facade.form.enabled).toBe(true);
    expect(facade.banner()).toEqual({ kind: 'error', text: UI_TEXTS['error.network'] });
  });

  it('shows the required text for a missing value only', () => {
    const facade = filled();
    facade.submit();
    http.expectOne(url).error(new ProgressEvent('error'));

    facade.form.controls.userName.setErrors({ maxlength: true });

    expect(facade.fieldError('userName')).toBeNull();
  });
});
