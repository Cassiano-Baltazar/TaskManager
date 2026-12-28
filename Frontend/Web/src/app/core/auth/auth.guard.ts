import { inject } from '@angular/core';
import { CanActivateFn, Router } from '@angular/router';
import { SessionStore } from './session.store';

export const authGuard: CanActivateFn = () =>
  inject(SessionStore).current() !== null || inject(Router).parseUrl('/login');

export const guestGuard: CanActivateFn = () =>
  inject(SessionStore).current() === null || inject(Router).parseUrl('/tasks');
