import { Injectable, signal } from '@angular/core';

export interface Toast {
  readonly kind: 'success' | 'error';
  readonly text: string;
}

const DURATION_MS: Record<Toast['kind'], number> = { success: 4000, error: 6000 };

/** One toast at a time; a new one replaces it. */
@Injectable({ providedIn: 'root' })
export class ToastService {
  private readonly current = signal<Toast | null>(null);
  private timer: ReturnType<typeof setTimeout> | undefined;

  readonly toast = this.current.asReadonly();

  success(text: string): void {
    this.show({ kind: 'success', text });
  }

  error(text: string): void {
    this.show({ kind: 'error', text });
  }

  dismiss(): void {
    clearTimeout(this.timer);
    this.current.set(null);
  }

  private show(toast: Toast): void {
    this.dismiss();
    this.current.set(toast);
    this.timer = setTimeout(() => this.dismiss(), DURATION_MS[toast.kind]);
  }
}
