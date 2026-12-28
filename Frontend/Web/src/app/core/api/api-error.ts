import { HttpErrorResponse } from '@angular/common/http';
import { UI_TEXTS } from '../../shared/ui-texts';

export interface ApiError {
  /** HTTP status; 0 when the server could not be reached. */
  readonly status: number;
  /** Ready to be shown to the user. */
  readonly message: string;
  readonly fieldErrors: Readonly<Record<string, string>>;
}

export const HttpStatus = {
  network: 0,
  badRequest: 400,
  unauthorized: 401,
  notFound: 404,
  conflict: 409,
} as const;

interface ErrorBody {
  message?: unknown;
  errors?: unknown;
}

/** Error bodies are not always JSON (contract 6), so nothing about them is taken for granted. */
export function toApiError(
  error: unknown,
  /** Texts for a status whose body has no message. */
  fallbacks: Readonly<Record<number, string>> = {},
): ApiError {
  if (!(error instanceof HttpErrorResponse)) {
    return { status: -1, message: UI_TEXTS['error.generic'], fieldErrors: {} };
  }
  if (error.status === HttpStatus.network) {
    return { status: error.status, message: UI_TEXTS['error.network'], fieldErrors: {} };
  }
  const body = toErrorBody(error.error);
  return {
    status: error.status,
    message:
      typeof body.message === 'string' && body.message
        ? body.message
        : (fallbacks[error.status] ?? UI_TEXTS['error.generic']),
    fieldErrors: toFieldErrors(body.errors),
  };
}

/** A request for a file receives the JSON of an error as bytes too. */
function toErrorBody(body: unknown): ErrorBody {
  return ((body instanceof ArrayBuffer ? parseJson(body) : body) ?? {}) as ErrorBody;
}

function parseJson(bytes: ArrayBuffer): unknown {
  try {
    return JSON.parse(new TextDecoder().decode(bytes));
  } catch {
    return null;
  }
}

export function firstMessage(error: ApiError): string {
  return Object.values(error.fieldErrors)[0] ?? error.message;
}

function toFieldErrors(errors: unknown): Record<string, string> {
  const result: Record<string, string> = {};
  if (!Array.isArray(errors)) return result;
  for (const item of errors as { field?: unknown; message?: unknown }[]) {
    if (typeof item?.field === 'string' && typeof item.message === 'string') {
      result[item.field] = item.message;
    }
  }
  return result;
}
