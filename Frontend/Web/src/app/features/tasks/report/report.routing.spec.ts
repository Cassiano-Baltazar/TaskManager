import { provideHttpClient } from '@angular/common/http';
import { provideLocationMocks } from '@angular/common/testing';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { Router, provideRouter } from '@angular/router';
import { RouterTestingHarness } from '@angular/router/testing';
import { routes } from '../../../app.routes';
import { API_BASE_URL } from '../../../core/api/api-url';
import { SessionStore } from '../../../core/auth/session.store';
import { API, loginResponse } from '../../../core/auth/testing';
import { ToastService } from '../../../shared/toast/toast.service';
import { page } from '../testing';
import { MACHINE_TIME_ZONE } from './report.facade';

/** The task screen and the report over it, joined by the routes of the application. */
describe('Report over the task screen', () => {
  let harness: RouterTestingHarness;
  let http: HttpTestingController;
  let router: Router;

  beforeAll(() => {
    HTMLDialogElement.prototype.showModal = () => undefined;
    HTMLDialogElement.prototype.close = () => undefined;
    HTMLElement.prototype.scrollIntoView = () => undefined;
  });

  beforeEach(async () => {
    vi.stubGlobal('matchMedia', () => ({
      matches: true,
      addEventListener: () => undefined,
      removeEventListener: () => undefined,
    }));
    // jsdom has no layout: an element has a box here unless its own style hides it.
    vi.spyOn(HTMLElement.prototype, 'getClientRects').mockImplementation(function (
      this: HTMLElement,
    ) {
      const boxes = getComputedStyle(this).display === 'none' ? [] : [{}];
      return boxes as unknown as DOMRectList;
    });
    localStorage.clear();
    TestBed.configureTestingModule({
      providers: [
        provideRouter(routes),
        provideLocationMocks(),
        provideHttpClient(),
        provideHttpClientTesting(),
        { provide: API_BASE_URL, useValue: API },
        { provide: MACHINE_TIME_ZONE, useValue: 'UTC' },
      ],
    });
    TestBed.inject(SessionStore).start(loginResponse());
    http = TestBed.inject(HttpTestingController);
    router = TestBed.inject(Router);
    // What bootstrapping the application does: without it, Back would not move the router.
    router.setUpLocationChangeListener();
    harness = await RouterTestingHarness.create('/tasks');
    // Focus works on elements of the document only.
    document.body.append(harness.fixture.nativeElement);
    answerLists();
    await harness.fixture.whenStable();
  });

  afterEach(() => {
    harness.fixture.nativeElement.remove();
    vi.unstubAllGlobals();
    vi.restoreAllMocks();
  });

  const root = () => harness.fixture.nativeElement as HTMLElement;
  const find = <E extends HTMLElement = HTMLElement>(selector: string) =>
    root().querySelector<E>(selector);
  const listRequests = () => http.match((r) => r.url === `${API}/tasks`);
  const answerLists = () => listRequests().forEach((request) => request.flush(page()));
  const reportButton = () => find('.toolbar__report')!;

  async function choose(selector: string, label: string): Promise<void> {
    const select = find<HTMLSelectElement>(selector)!;
    select.selectedIndex = Array.from(select.options).findIndex(
      (option) => option.textContent!.trim() === label,
    );
    select.dispatchEvent(new Event('change'));
    await harness.fixture.whenStable();
  }

  function type(selector: string, text: string): void {
    const input = find<HTMLInputElement>(selector)!;
    input.value = text;
    input.dispatchEvent(new Event('input'));
  }

  const selected = (selector: string) =>
    find<HTMLSelectElement>(selector)!.selectedOptions[0]?.textContent!.trim();

  async function reportShown(): Promise<void> {
    await vi.waitFor(() => expect(find('app-report-page')).not.toBeNull());
    http.match(`${API}/time-zones`).forEach((request) => request.flush({ data: [] }));
    await harness.fixture.whenStable();
  }

  async function openReport(): Promise<void> {
    reportButton().click();
    await reportShown();
  }

  async function back(): Promise<void> {
    find('app-report-page [aria-label="Back"]')!.click();
    await vi.waitFor(() => expect(find('app-report-page')).toBeNull());
    await harness.fixture.whenStable();
  }

  it('opens with the filters of the list, the search still being typed included', async () => {
    await choose('#priority', 'High');
    answerLists();
    type('#search', 'read');

    await openReport();

    expect(router.url).toBe('/tasks/report');
    expect(find<HTMLInputElement>('#report-search')!.value).toBe('read');
    expect(selected('#report-priority')).toBe('High');
  });

  it('keeps its changes to itself: the list is neither changed nor reloaded', async () => {
    await openReport();

    await choose('#report-priority', 'Low');
    await choose('#report-status', 'Done');
    await choose('#report-sort', 'Oldest first');

    expect(listRequests()).toEqual([]);
    await back();
    expect([selected('#priority'), selected('#status'), selected('#sort')]).toEqual([
      'All',
      'All',
      'Newest first',
    ]);
    expect(listRequests()).toEqual([]);
  });

  it('cannot be reached while covered, and gets the focus back on Report', async () => {
    const screen = find('.screen')!;
    expect(screen.hasAttribute('inert')).toBe(false);

    await openReport();
    expect(screen.hasAttribute('inert')).toBe(true);

    await back();
    expect(screen.hasAttribute('inert')).toBe(false);
    await vi.waitFor(() => expect(document.activeElement!.hasAttribute('data-report')).toBe(true));
  });

  it('shows no dialog over the report, and shows it again with what was typed', async () => {
    find<HTMLButtonElement>('.toolbar__new')!.click();
    await harness.fixture.whenStable();
    type('app-task-editor input', 'Half written');

    await router.navigateByUrl('/tasks/report');
    await reportShown();
    expect(find('dialog')).toBeNull();

    await back();
    expect(find<HTMLInputElement>('app-task-editor input')!.value).toBe('Half written');
  });

  it.each(['.toolbar__report', '.toolbar__report-icon'])(
    'does not press %s again while Enter is held',
    (selector) => {
      const press = (repeat: boolean) => {
        const event = new KeyboardEvent('keydown', { key: 'Enter', repeat, cancelable: true });
        find(selector)!.dispatchEvent(event);
        return event.defaultPrevented;
      };

      expect([press(false), press(true)]).toEqual([false, true]);
    },
  );

  it('says so when the report screen cannot be loaded', async () => {
    vi.spyOn(router, 'navigate').mockRejectedValue(new Error('chunk not loaded'));

    reportButton().click();

    await vi.waitFor(() =>
      expect(TestBed.inject(ToastService).toast()).toEqual({
        kind: 'error',
        text: 'Cannot reach the server. Check your connection and try again.',
      }),
    );
  });
});
