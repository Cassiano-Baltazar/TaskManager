import { Injectable, computed, signal } from '@angular/core';
import { LoginResponse } from './auth.models';

export interface Session {
  /** Tells sessions apart, so that late answers of an ended one are ignored. */
  readonly id: number;
  readonly userName: string;
  readonly accessToken: string;
  readonly refreshToken: string;
}

export type SessionEndReason = 'signedOut' | 'expired';

/** The session and its tokens live in memory only (decision 0003). */
@Injectable({ providedIn: 'root' })
export class SessionStore {
  private readonly session = signal<Session | null>(null);
  private readonly endedByExpiry = signal(false);
  private lastId = 0;

  readonly current = this.session.asReadonly();
  readonly expired = this.endedByExpiry.asReadonly();
  readonly userName = computed(() => this.session()?.userName ?? '');

  start(login: LoginResponse): void {
    this.endedByExpiry.set(false);
    this.session.set({
      id: ++this.lastId,
      userName: login.user.userName,
      accessToken: login.token,
      refreshToken: login.refreshToken,
    });
  }

  renew(sessionId: number, accessToken: string): void {
    this.session.update((session) =>
      session?.id === sessionId ? { ...session, accessToken } : session,
    );
  }

  end(reason: SessionEndReason): void {
    this.endedByExpiry.set(reason === 'expired');
    this.session.set(null);
  }

  isCurrent(sessionId: number): boolean {
    return this.session()?.id === sessionId;
  }
}
