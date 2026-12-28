import { HttpClient, HttpParameterCodec, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { API_BASE_URL } from '../../core/api/api-url';
import { Task, TaskDraft, TaskPage, TaskStatus } from './task.model';
import { PAGE_SIZE, SORT_OPTIONS, TaskQuery } from './task-query';

/**
 * The default codec of HttpParams leaves "+" as it is, and the API reads it as a space (contract 4.1).
 * A lone surrogate, half of a character, would make encodeURIComponent throw and break the list.
 */
const strictCodec: HttpParameterCodec = {
  encodeKey: (key) => encodeURIComponent(key),
  encodeValue: (value) => encodeURIComponent(value.replace(/\p{Surrogate}/gu, '\uFFFD')),
  decodeKey: (key) => decodeURIComponent(key),
  decodeValue: (value) => decodeURIComponent(value),
};

@Injectable({ providedIn: 'root' })
export class TaskService {
  private readonly http = inject(HttpClient);
  private readonly url = `${inject(API_BASE_URL)}/tasks`;

  list(query: TaskQuery, pageSize = PAGE_SIZE): Observable<TaskPage> {
    return this.http.get<TaskPage>(this.url, { params: toParams(query, pageSize) });
  }

  get(id: number): Observable<Task> {
    return this.http.get<Task>(`${this.url}/${id}`);
  }

  create(draft: TaskDraft): Observable<Task> {
    return this.http.post<Task>(this.url, draft);
  }

  update(id: number, draft: TaskDraft): Observable<Task> {
    return this.http.put<Task>(`${this.url}/${id}`, draft);
  }

  changeStatus(id: number, status: TaskStatus): Observable<Task> {
    return this.http.patch<Task>(`${this.url}/${id}/status`, { status });
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.url}/${id}`);
  }
}

function toParams(
  { search, status, priority, sort, pageIndex }: TaskQuery,
  pageSize: number,
): HttpParams {
  const { sortBy, sortDirection } = SORT_OPTIONS[sort];
  const values = {
    search,
    status,
    priority,
    sortBy,
    sortDirection,
    pageIndex,
    pageSize,
  };
  return Object.entries(values)
    .filter(([, value]) => value !== null && value !== '')
    .reduce(
      (params, [name, value]) => params.set(name, String(value)),
      new HttpParams({ encoder: strictCodec }),
    );
}
