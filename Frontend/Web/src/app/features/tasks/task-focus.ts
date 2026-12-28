import { CardControl, FocusRequest } from './task-view';

const CONTROLS: Record<CardControl, string> = {
  statusAction: '[data-status-action]',
  edit: '[data-edit]',
  delete: '[data-delete]',
  moveBack: '[data-move-back]',
};

export function controlOf(element: Element): CardControl | null {
  const controls = Object.keys(CONTROLS) as CardControl[];
  return controls.find((control) => element.matches(CONTROLS[control])) ?? null;
}

/** Keeps the keyboard focus from being lost when a view shows a change (design system 1 and 4.9). */
export function moveFocus(
  root: HTMLElement,
  { taskId, focus, control }: FocusRequest,
  keptControl: CardControl = 'statusAction',
): void {
  if (focus === 'none') return;
  const active = document.activeElement;
  const isLost = !active || active === document.body || !active.isConnected;
  const buttons = visible(root, `[data-task-id="${taskId}"]`);
  // Never taken from where the user has moved it meanwhile.
  if (!isLost && (focus === 'keep' || !buttons?.contains(active))) return;
  const wanted = control ?? (focus === 'status' ? 'statusAction' : keptControl);
  const ofTask = focus === 'newTask' ? null : buttons?.querySelector<HTMLElement>(CONTROLS[wanted]);
  const target = ofTask ?? visible(root, '[data-new-task]');
  target?.focus();
}

/** Both layouts of a view are in the page; only the one on screen has a box. */
function visible(root: HTMLElement, selector: string): HTMLElement | undefined {
  return Array.from(root.querySelectorAll<HTMLElement>(selector)).find(
    (element) => element.getClientRects().length > 0,
  );
}
