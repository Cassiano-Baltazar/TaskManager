import { DestroyRef, Signal, inject, signal } from '@angular/core';

/** The same width as $breakpoint-desktop in the styles. */
const BREAKPOINT_DESKTOP = 1024;

const desktopQuery = (): MediaQueryList => matchMedia(`(min-width: ${BREAKPOINT_DESKTOP}px)`);

export const isDesktop = (): boolean => desktopQuery().matches;

/** isDesktop that follows the window, for what CSS cannot do. To be called in an injection context. */
export function injectDesktop(): Signal<boolean> {
  const query = desktopQuery();
  const matches = signal(query.matches);
  const update = ({ matches: isWide }: MediaQueryListEvent) => matches.set(isWide);
  query.addEventListener('change', update);
  inject(DestroyRef).onDestroy(() => query.removeEventListener('change', update));
  return matches;
}
