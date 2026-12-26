/** Payloads of the /auth endpoints (contract 2). */
export interface User {
  readonly id: number;
  readonly userName: string;
}

export interface LoginResponse {
  readonly token: string;
  readonly expiresAt: string;
  readonly refreshToken: string;
  readonly sessionExpiresAt: string;
  readonly user: User;
}

export interface RefreshResponse {
  readonly token: string;
  readonly expiresAt: string;
  readonly sessionExpiresAt: string;
}
