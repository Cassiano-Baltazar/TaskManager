import { Injectable, InjectionToken, computed, inject, signal } from '@angular/core';

/** The IANA name of the zone of this machine; empty when the browser does not know it. */
export const MACHINE_TIME_ZONE = new InjectionToken<string>('MACHINE_TIME_ZONE', {
  providedIn: 'root',
  factory: () => Intl.DateTimeFormat().resolvedOptions().timeZone ?? '',
});

export const UTC = 'UTC';

/** The zone of the days of the list and the board (contract 4.1.1), kept until the app restarts. */
@Injectable({ providedIn: 'root' })
export class TaskZone {
  private readonly machineZone = inject(MACHINE_TIME_ZONE);
  private readonly refused = signal(false);

  /** True when the days are in UTC because the zone of the machine is not known. */
  readonly isFallback = computed(() => this.refused() || this.machineZone === '');
  readonly name = computed(() => (this.isFallback() ? UTC : this.machineZone));

  refuse(): void {
    this.refused.set(true);
  }
}
