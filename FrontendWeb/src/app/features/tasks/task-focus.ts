import { FocusRequest } from './task-list.facade';

/** Keeps the keyboard focus from being lost when the list shows a change (design system, section 1). */
export function moveFocus(root: HTMLElement, { taskId, focus }: FocusRequest): void {
  const active = document.activeElement;
  const isLost = !active || active === document.body || !active.isConnected;
  const buttons = visible(root, `[data-task-id="${taskId}"]`);
  // Never taken from where the user has moved it meanwhile.
  if (!isLost && (focus === 'keep' || !buttons?.contains(active))) return;
  const statusAction = focus === 'newTask' ? null : buttons?.querySelector('[data-status-action]');
  const target = (statusAction as HTMLElement | null) ?? visible(root, '[data-new-task]');
  target?.focus();
}

/** The table and the cards are both in the page; only the one of the current layout has a box. */
function visible(root: HTMLElement, selector: string): HTMLElement | undefined {
  return Array.from(root.querySelectorAll<HTMLElement>(selector)).find(
    (element) => element.getClientRects().length > 0,
  );
}
