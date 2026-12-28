import { provideHttpClient } from '@angular/common/http';
import {
  HttpTestingController,
  TestRequest,
  provideHttpClientTesting,
} from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { DestroyRef } from '@angular/core';
import { API_BASE_URL } from '../../../core/api/api-url';
import { API } from '../../../core/auth/testing';
import { CurrentTaskView } from '../current-task-view';
import { TaskActionsFacade } from '../task-actions.facade';
import { TaskEditorFacade } from '../task-editor.facade';
import { TaskFailures } from '../task-failures';
import { TaskFilters } from '../task-filters';
import { TaskView } from '../task-view';
import { Task, TaskPage, TaskStatus } from '../task.model';
import { task } from '../testing';
import { TaskBoardFacade } from './task-board.facade';

export const tasks = (count: number, status = TaskStatus.ToDo, first = 1): Task[] =>
  Array.from({ length: count }, (_, index) => task({ id: first + index, status }));

export const columnPage = (data: Task[], totalResults = data.length): TaskPage => ({
  data,
  pageIndex: 1,
  pageSize: 20,
  totalPages: Math.ceil(totalResults / 20),
  totalResults,
});

export function setUpBoard() {
  TestBed.configureTestingModule({
    providers: [
      provideHttpClient(),
      provideHttpClientTesting(),
      { provide: API_BASE_URL, useValue: API },
      TaskFilters,
      TaskBoardFacade,
      CurrentTaskView,
      { provide: TaskView, useExisting: CurrentTaskView },
      TaskFailures,
      TaskActionsFacade,
      TaskEditorFacade,
    ],
  });
  const http = TestBed.inject(HttpTestingController);
  const isList =
    (status: TaskStatus) => (request: { method: string; url: string; params: unknown }) =>
      request.method === 'GET' &&
      request.url === `${API}/tasks` &&
      (request.params as { get(name: string): string | null }).get('status') === String(status);
  const column = (status: TaskStatus): TestRequest => http.expectOne(isList(status));
  /** Answers the pending call of each column, in the order To do, Doing, Done. */
  const answer = (todo: Task[] = [], doing: Task[] = [], done: Task[] = []) =>
    [todo, doing, done].forEach((data, status) => column(status).flush(columnPage(data)));

  /** As BoardView does: the board is the view on screen. */
  const open = (): TaskBoardFacade => {
    const board = TestBed.inject(TaskBoardFacade);
    TestBed.inject(CurrentTaskView).show(board, TestBed.inject(DestroyRef));
    return board;
  };

  return { http, column, answer, open };
}
