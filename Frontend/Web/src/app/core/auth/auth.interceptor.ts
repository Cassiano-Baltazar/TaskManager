import {
  HttpErrorResponse,
  HttpEvent,
  HttpHandlerFn,
  HttpInterceptorFn,
  HttpRequest,
} from '@angular/common/http';
import { inject } from '@angular/core';
import { EMPTY, Observable, catchError, filter, of, switchMap, throwError } from 'rxjs';
import { HttpStatus } from '../api/api-error';
import { API_BASE_URL, isApiUrl, isAuthUrl } from '../api/api-url';
import { AuthService } from './auth.service';
import { Session, SessionStore } from './session.store';

/** Adds the access token and renews it once on a 401 (contract 2.5). */
export const authInterceptor: HttpInterceptorFn = (request, next) => {
  const base = inject(API_BASE_URL);
  const store = inject(SessionStore);
  const session = store.current();
  if (!session || !isApiUrl(request.url, base) || isAuthUrl(request.url, base)) {
    return next(request);
  }
  return sendInSession(request, next, session, inject(AuthService), store);
};

function sendInSession(
  request: HttpRequest<unknown>,
  next: HttpHandlerFn,
  used: Session,
  auth: AuthService,
  store: SessionStore,
): Observable<HttpEvent<unknown>> {
  const send = (token: string) =>
    next(request.clone({ setHeaders: { Authorization: `Bearer ${token}` } }));

  const onError = (error: unknown, retry: () => Observable<HttpEvent<unknown>>) => {
    if (!store.isCurrent(used.id)) return EMPTY;
    return isUnauthorized(error) ? retry() : throwError(() => error);
  };

  const renewedToken = () => {
    const latest = store.current()!.accessToken;
    return latest === used.accessToken ? auth.renewAccessToken(used.id) : of(latest);
  };

  // A second 401 ends the session; it never starts another refresh.
  const giveUp = () => {
    auth.expireSession();
    return EMPTY;
  };

  const repeat = () =>
    renewedToken().pipe(
      switchMap((token) =>
        send(token).pipe(catchError((error: unknown) => onError(error, giveUp))),
      ),
    );

  return send(used.accessToken).pipe(
    catchError((error: unknown) => onError(error, repeat)),
    filter(() => store.isCurrent(used.id)),
  );
}

function isUnauthorized(error: unknown): boolean {
  return error instanceof HttpErrorResponse && error.status === HttpStatus.unauthorized;
}
