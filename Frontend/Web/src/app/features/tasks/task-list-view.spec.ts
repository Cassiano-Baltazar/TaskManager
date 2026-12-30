import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { API_BASE_URL } from '../../core/api/api-url';
import { API } from '../../core/auth/testing';
import { UI_TEXTS } from '../../shared/ui-texts';
import { CurrentTaskView } from './current-task-view';
import { TaskActionsFacade } from './task-actions.facade';
import { TaskEditorFacade } from './task-editor.facade';
import { TaskFailures } from './task-failures';
import { TaskFilters } from './task-filters';
import { TaskListView } from './task-list-view';
import { TaskView } from './task-view';
import { TaskStatus } from './task.model';
import { page } from './testing';

describe('TaskListView', () => {
  /** As the task page provides it: the list of the view is the only one. */
  beforeEach(() =>
    TestBed.configureTestingModule({
      providers: [
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: API },
        TaskFilters,
        CurrentTaskView,
        { provide: TaskView, useExisting: CurrentTaskView },
        TaskFailures,
        TaskActionsFacade,
        TaskEditorFacade,
      ],
    }),
  );

  it('explains that only Done tasks have a finish date', async () => {
    const filters = TestBed.inject(TaskFilters);
    filters.setDateField('finished');
    filters.typeDay('from', '2026-12-01');
    filters.applyPeriodNow();
    filters.setStatus(TaskStatus.ToDo);

    const fixture = TestBed.createComponent(TaskListView);
    fixture.detectChanges();
    TestBed.inject(HttpTestingController)
      .expectOne((r) => r.url === `${API}/tasks`)
      .flush(page([]));
    await fixture.whenStable();

    expect(fixture.nativeElement.textContent).toContain(UI_TEXTS['period.onlyDone']);
  });
});
