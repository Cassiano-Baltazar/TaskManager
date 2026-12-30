import { HttpClient, HttpParameterCodec, HttpParams } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, catchError, throwError } from 'rxjs';
import { HttpStatus, toApiError } from '../../core/api/api-error';
import { API_BASE_URL } from '../../core/api/api-url';
import { hasDays } from './period';
import { Task, TaskDraft, TaskPage, TaskStatus } from './task.model';
import { PAGE_SIZE, SORT_OPTIONS, Selection, TaskQuery } from './task-query';
import { TaskZone, UTC } from './task-zone';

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
  private readonly zone = inject(TaskZone);

  /** With a period, a zone the API does not know is replaced by UTC, once (contract 4.1.1). */
  list(query: TaskQuery, pageSize = PAGE_SIZE): Observable<TaskPage> {
    const zone = this.zone.name();
    return this.getPage(query, pageSize, zone).pipe(
      catchError((error: unknown) => {
        if (zone === UTC || !refusesZone(error)) return throwError(() => error);
        this.zone.refuse();
        return this.getPage(query, pageSize, UTC);
      }),
    );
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

  private getPage(query: TaskQuery, pageSize: number, zone: string): Observable<TaskPage> {
    let params = toFilterParams(query).set('pageIndex', query.pageIndex).set('pageSize', pageSize);
    if (hasDays(query.period)) params = params.set('timeZone', zone);
    return this.http.get<TaskPage>(this.url, { params });
  }
}

function refusesZone(error: unknown): boolean {
  const { status, fieldErrors } = toApiError(error);
  return status === HttpStatus.badRequest && 'timeZone' in fieldErrors;
}

/** Search, filters, period and sort, as the list and the report send them (contract 4.1, 4.8). */
export function toFilterParams({ search, status, priority, sort, period }: Selection): HttpParams {
  const { sortBy, sortDirection } = SORT_OPTIONS[sort];
  const { dateField, from: dateFrom, to: dateTo } = period;
  const dates = hasDays(period) ? { dateField, dateFrom, dateTo } : {};
  const values = { search, status, priority, ...dates, sortBy, sortDirection };
  return Object.entries(values)
    .filter(([, value]) => value !== null && value !== '')
    .reduce(
      (params, [name, value]) => params.set(name, String(value)),
      new HttpParams({ encoder: strictCodec }),
    );
}
