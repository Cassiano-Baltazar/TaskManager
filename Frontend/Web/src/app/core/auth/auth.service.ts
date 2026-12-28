import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Router } from '@angular/router';
import {
  EMPTY,
  Observable,
  catchError,
  filter,
  finalize,
  map,
  shareReplay,
  tap,
  throwError,
} from 'rxjs';
import { HttpStatus, toApiError } from '../api/api-error';
import { API_BASE_URL } from '../api/api-url';
import { LoginResponse, RefreshResponse } from './auth.models';
import { Session, SessionStore } from './session.store';

interface PendingRefresh {
  readonly sessionId: number;
  readonly token$: Observable<string>;
}

@Injectable({ providedIn: 'root' })
export class AuthService {
  private readonly http = inject(HttpClient);
  private readonly store = inject(SessionStore);
  private readonly router = inject(Router);
  private readonly url = `${inject(API_BASE_URL)}/auth`;
  private pending: PendingRefresh | null = null;

  login(userName: string, password: string): Observable<void> {
    return this.http.post<LoginResponse>(`${this.url}/login`, { userName, password }).pipe(
      tap((response) => this.store.start(response)),
      map(() => undefined),
    );
  }

  /** Leaves at once; the server is told in the background (contract 2.5). */
  signOut(): void {
    const session = this.store.current();
    this.leave('signedOut');
    if (!session) return;
    this.http
      .post(`${this.url}/logout`, { refreshToken: session.refreshToken })
      .subscribe({ error: () => undefined });
  }

  expireSession(): void {
    this.leave('expired');
  }

  /**
   * New access token of the current session; concurrent callers share one call.
   * Completes without a value when the session ends meanwhile.
   */
  renewAccessToken(sessionId: number): Observable<string> {
    const session = this.store.current();
    if (session?.id !== sessionId) return EMPTY;
    if (this.pending?.sessionId !== sessionId) {
      this.pending = { sessionId, token$: this.refresh(session) };
    }
    return this.pending.token$;
  }

  private refresh({ id, refreshToken }: Session): Observable<string> {
    return this.http.post<RefreshResponse>(`${this.url}/refresh`, { refreshToken }).pipe(
      map(({ token }) => this.accept(id, token)),
      catchError((error: unknown) => this.refreshFailed(id, error)),
      filter((token): token is string => token !== null),
      finalize(() => {
        if (this.pending?.sessionId === id) this.pending = null;
      }),
      shareReplay({ bufferSize: 1, refCount: false }),
    );
  }

  private accept(sessionId: number, token: string): string | null {
    if (!this.store.isCurrent(sessionId)) return null;
    this.store.renew(sessionId, token);
    return token;
  }

  private refreshFailed(sessionId: number, error: unknown): Observable<never> {
    if (!this.store.isCurrent(sessionId)) return EMPTY;
    const { status } = toApiError(error);
    if (status !== HttpStatus.unauthorized && status !== HttpStatus.badRequest) {
      return throwError(() => error);
    }
    this.expireSession();
    return EMPTY;
  }

  private leave(reason: 'signedOut' | 'expired'): void {
    this.store.end(reason);
    void this.router.navigateByUrl('/login');
  }
}
