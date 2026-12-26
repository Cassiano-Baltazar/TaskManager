import { Routes } from '@angular/router';
import { authGuard, guestGuard } from './core/auth/auth.guard';
import { UI_TEXTS } from './shared/ui-texts';

const title = UI_TEXTS['app.title'];

export const routes: Routes = [
  {
    path: 'login',
    title,
    canActivate: [guestGuard],
    loadComponent: () => import('./features/login/login.page').then((module) => module.LoginPage),
  },
  {
    path: 'tasks',
    title,
    canActivate: [authGuard],
    loadComponent: () =>
      import('./features/tasks/task-list.page').then((module) => module.TaskListPage),
  },
  { path: '**', redirectTo: 'tasks' },
];
