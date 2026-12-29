import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable, map } from 'rxjs';
import { API_BASE_URL } from '../../../core/api/api-url';
import { Selection } from '../task-query';
import { toFilterParams } from '../task.service';

export interface TimeZone {
  readonly name: string;
  /** Today's offset, "+HH:MM" or "-HH:MM"; for display only (contract 4.9). */
  readonly offset: string;
}

@Injectable({ providedIn: 'root' })
export class ReportService {
  private readonly http = inject(HttpClient);
  private readonly base = inject(API_BASE_URL);

  timeZones(): Observable<readonly TimeZone[]> {
    return this.http
      .get<{ data: TimeZone[] }>(`${this.base}/time-zones`)
      .pipe(map(({ data }) => data));
  }

  /** The bytes of the PDF of every task that matches (contract 4.8). */
  generate(selection: Selection, timeZone: string): Observable<ArrayBuffer> {
    return this.http.get(`${this.base}/tasks/report`, {
      params: toFilterParams(selection).set('timeZone', timeZone),
      responseType: 'arraybuffer',
    });
  }
}
