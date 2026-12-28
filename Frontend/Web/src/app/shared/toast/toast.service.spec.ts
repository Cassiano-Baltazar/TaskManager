import { TestBed } from '@angular/core/testing';
import { ToastService } from './toast.service';

describe('ToastService', () => {
  let service: ToastService;

  beforeEach(() => {
    vi.useFakeTimers();
    service = TestBed.inject(ToastService);
  });

  afterEach(() => vi.useRealTimers());

  it.each([
    ['success', 4000],
    ['error', 6000],
  ] as const)('shows a %s toast for %i ms', (kind, duration) => {
    service[kind]('Done');

    vi.advanceTimersByTime(duration - 1);
    expect(service.toast()).toEqual({ kind, text: 'Done' });
    vi.advanceTimersByTime(1);
    expect(service.toast()).toBeNull();
  });

  it('keeps one toast, with its own time', () => {
    service.success('first');
    vi.advanceTimersByTime(3000);
    service.error('second');
    vi.advanceTimersByTime(3000);

    expect(service.toast()!.text).toBe('second');
    service.dismiss();
    expect(service.toast()).toBeNull();
  });
});
