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

export const PAGE_SIZE = 20;
export const SEARCH_MAX_LENGTH = 100;

export interface TaskQuery {
  readonly search: string;
  readonly status: TaskStatus | null;
  readonly priority: TaskPriority | null;
  readonly sort: SortOption;
  readonly pageIndex: number;
}

export const INITIAL_QUERY: TaskQuery = {
  search: '',
  status: null,
  priority: null,
  sort: 'newest',
  pageIndex: 1,
};
