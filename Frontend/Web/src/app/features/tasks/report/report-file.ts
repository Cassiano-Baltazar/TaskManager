import { DestroyRef, Injectable, inject } from '@angular/core';

/**
 * The last PDF received, as a URL the browser can open. The tab that shows it may still save it, so
 * it outlives the report screen: the task page provides this, which lasts as long as the session.
 */
@Injectable()
export class ReportFile {
  private url: string | null = null;

  constructor() {
    inject(DestroyRef).onDestroy(() => this.release());
  }

  keep(bytes: ArrayBuffer): string {
    this.release();
    // The type is set here: a type sent by the server could make the browser run the content.
    this.url = URL.createObjectURL(new Blob([bytes], { type: 'application/pdf' }));
    return this.url;
  }

  /** False when the browser blocked the new tab. With noopener it would always look blocked. */
  show(url: string): boolean {
    return window.open(url, '_blank') !== null;
  }

  private release(): void {
    if (this.url) URL.revokeObjectURL(this.url);
    this.url = null;
  }
}
