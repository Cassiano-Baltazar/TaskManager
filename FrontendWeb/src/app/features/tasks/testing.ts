import { provideHttpClient } from '@angular/common/http';
import {
  HttpTestingController,
  TestRequest,
  provideHttpClientTesting,
} from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { API_BASE_URL } from '../../core/api/api-url';
import { API } from '../../core/auth/testing';
import { Task, TaskPage, TaskPriority, TaskStatus } from './task.model';
import { TaskActionsFacade } from './task-actions.facade';
import { TaskEditorFacade } from './task-editor.facade';
import { TaskFailures } from './task-failures';
import { TaskFilters } from './task-filters';
import { TaskView } from './task-view';
import { TaskListFacade } from './task-list.facade';

export const task = (changes: Partial<Task> = {}): Task => ({
  id: 42,
  description: 'Write the README',
  priority: TaskPriority.Medium,
  status: TaskStatus.ToDo,
  created: '2026-12-26T17:30:00.000Z',
  finished: null,
  ...changes,
});

export const page = (data: Task[] = [task()], pageIndex = 1, totalPages = 1): TaskPage => ({
  data,
  pageIndex,
  pageSize: 20,
  totalPages,
  totalResults: data.length,
});

export function setUpTaskFacades() {
  TestBed.configureTestingModule({
    providers: [
      provideHttpClient(),
      provideHttpClientTesting(),
      { provide: API_BASE_URL, useValue: API },
      TaskFilters,
      TaskListFacade,
      { provide: TaskView, useExisting: TaskListFacade },
      TaskFailures,
      TaskActionsFacade,
      TaskEditorFacade,
    ],
  });
  const http = TestBed.inject(HttpTestingController);
  const listRequests = (): TestRequest[] =>
    http.match((r) => r.method === 'GET' && r.url === `${API}/tasks`);
  const listRequest = (): TestRequest =>
    http.expectOne((r) => r.method === 'GET' && r.url === `${API}/tasks`);

  return { http, listRequest, listRequests };
}

export const fail = (request: TestRequest, status: number, message?: string) =>
  request.flush(message ? { success: false, message, errors: [] } : null, {
    status,
    statusText: 'x',
  });
