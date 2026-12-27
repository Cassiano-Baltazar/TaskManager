import { LoginResponse } from './auth.models';

export const API = 'http://api.test/TaskManagerAPI/v1';

export const loginResponse = (token = 'access-1', userName = 'admin'): LoginResponse => ({
  token,
  refreshToken: `refresh-of-${token}`,
  expiresAt: '2026-12-26T18:30:00.000Z',
  sessionExpiresAt: '2026-12-27T01:30:00.000Z',
  user: { id: 1, userName },
});

export const UNAUTHORIZED = { status: 401, statusText: 'Unauthorized' };
