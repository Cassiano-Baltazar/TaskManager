import { UI_TEXTS } from '../../shared/ui-texts';
import { TaskPriority, TaskStatus } from './task.model';

export const SORT_OPTIONS = {
  newest: { label: UI_TEXTS['sort.newest'], sortBy: 'created', sortDirection: 'desc' },
  oldest: { label: UI_TEXTS['sort.oldest'], sortBy: 'created', sortDirection: 'asc' },
  priorityHigh: { label: UI_TEXTS['sort.priorityHigh'], sortBy: 'priority', sortDirection: 'desc' },
  priorityLow: { label: UI_TEXTS['sort.priorityLow'], sortBy: 'priority', sortDirection: 'asc' },
  description: { label: UI_TEXTS['sort.description'], sortBy: 'description', sortDirection: 'asc' },
} as const;

export type SortOption = keyof typeof SORT_OPTIONS;

export const SORT_CHOICES = Object.entries(SORT_OPTIONS).map(([value, { label }]) => ({
  value: value as SortOption,
  label,
}));

export const PAGE_SIZE = 20;
/** The largest page the API accepts (contract 4.1). */
export const MAX_PAGE_SIZE = 100;
export const SEARCH_MAX_LENGTH = 100;

/** What the user chose to see. */
export interface Selection {
  readonly search: string;
  readonly status: TaskStatus | null;
  readonly priority: TaskPriority | null;
  readonly sort: SortOption;
}

export interface TaskQuery extends Selection {
  readonly pageIndex: number;
}

export const INITIAL_SELECTION: Selection = {
  search: '',
  status: null,
  priority: null,
  sort: 'newest',
};

export function isFiltered({ search, status, priority }: Selection): boolean {
  return search !== '' || status !== null || priority !== null;
}
