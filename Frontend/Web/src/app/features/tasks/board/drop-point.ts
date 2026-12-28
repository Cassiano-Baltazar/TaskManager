import { TaskStatus } from '../task.model';

/** The column whose panel, header included, holds a point of the window. */
export function statusAt({ x, y }: { x: number; y: number }): TaskStatus | null {
  const panels = Array.from(document.querySelectorAll<HTMLElement>('app-board-column'));
  const panel = panels.find((element) => {
    const box = element.getBoundingClientRect();
    return x >= box.left && x <= box.right && y >= box.top && y <= box.bottom;
  });
  return panel ? (Number(panel.dataset['column']) as TaskStatus) : null;
}
