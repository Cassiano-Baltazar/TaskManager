import { IconName } from '../../shared/icon/icon-paths';
import { UI_TEXTS } from '../../shared/ui-texts';

/** Models and enumerations of the contract (section 3). */
export enum TaskStatus {
  ToDo = 0,
  Doing = 1,
  Done = 2,
}

export enum TaskPriority {
  Low = 0,
  Medium = 1,
  High = 2,
}

export interface Task {
  readonly id: number;
  readonly description: string;
  readonly priority: TaskPriority;
  readonly status: TaskStatus;
  readonly created: string;
  readonly finished: string | null;
}

export interface TaskDraft {
  readonly description: string;
  readonly priority: TaskPriority;
}

export interface TaskPage {
  readonly data: readonly Task[];
  readonly pageIndex: number;
  readonly pageSize: number;
  readonly totalPages: number;
  readonly totalResults: number;
}

export const DESCRIPTION_MAX_LENGTH = 100;

export interface EnumLook {
  readonly label: string;
  readonly icon: IconName;
  /** Suffix of the color tokens of this value. */
  readonly tone: string;
}

export const STATUS_LOOK: Record<TaskStatus, EnumLook> = {
  [TaskStatus.ToDo]: { label: UI_TEXTS['status.todo'], icon: 'radioUnchecked', tone: 'todo' },
  [TaskStatus.Doing]: { label: UI_TEXTS['status.doing'], icon: 'radioChecked', tone: 'doing' },
  [TaskStatus.Done]: { label: UI_TEXTS['status.done'], icon: 'checkCircle', tone: 'done' },
};

export const PRIORITY_LOOK: Record<TaskPriority, EnumLook> = {
  [TaskPriority.Low]: { label: UI_TEXTS['priority.low'], icon: 'arrowDown', tone: 'low' },
  [TaskPriority.Medium]: { label: UI_TEXTS['priority.medium'], icon: 'remove', tone: 'medium' },
  [TaskPriority.High]: { label: UI_TEXTS['priority.high'], icon: 'arrowUp', tone: 'high' },
};

export const STATUSES = [TaskStatus.ToDo, TaskStatus.Doing, TaskStatus.Done] as const;
export const PRIORITIES = [TaskPriority.Low, TaskPriority.Medium, TaskPriority.High] as const;

/** The options of the selects, in the order of the screens. */
export const STATUS_OPTIONS = STATUSES.map((value) => ({ value, ...STATUS_LOOK[value] }));
export const PRIORITY_OPTIONS = PRIORITIES.map((value) => ({ value, ...PRIORITY_LOOK[value] }));

/** The one step offered on a task in the list; Move back is in the editor and the board (contract 3.4). */
export const STATUS_ACTION: Record<
  TaskStatus,
  { readonly label: string; readonly target: TaskStatus }
> = {
  [TaskStatus.ToDo]: { label: UI_TEXTS['action.start'], target: TaskStatus.Doing },
  [TaskStatus.Doing]: { label: UI_TEXTS['action.complete'], target: TaskStatus.Done },
  [TaskStatus.Done]: { label: UI_TEXTS['action.reopen'], target: TaskStatus.Doing },
};

/** A status moves one step at a time, forward or back (contract 3.4). */
export const canStep = (from: TaskStatus, to: TaskStatus): boolean => Math.abs(to - from) === 1;
