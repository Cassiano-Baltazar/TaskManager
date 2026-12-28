import { InjectionToken } from '@angular/core';
import { environment } from '../../../environments/environment';

export const API_BASE_URL = new InjectionToken<string>('API_BASE_URL', {
  providedIn: 'root',
  factory: () => environment.apiBaseUrl,
});

/** True only for URLs under the API base, after `..` segments are resolved. */
export function isApiUrl(url: string, base: string): boolean {
  return pathUnder(url, base) !== null;
}

/** True for the calls that carry no access token and never start a refresh. */
export function isAuthUrl(url: string, base: string): boolean {
  return pathUnder(url, base)?.startsWith('auth/') ?? false;
}

function pathUnder(url: string, base: string): string | null {
  const absolute = (value: string) => new URL(value, document.baseURI).href;
  const root = `${absolute(base)}/`;
  const target = absolute(url);
  return target.startsWith(root) ? target.slice(root.length) : null;
}
