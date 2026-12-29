import { HttpErrorResponse } from '@angular/common/http';
import { UI_TEXTS } from '../../shared/ui-texts';
import { firstMessage, toApiError } from './api-error';

describe('toApiError', () => {
  it('keeps the API message and one message per field', () => {
    const error = toApiError(
      new HttpErrorResponse({
        status: 400,
        error: {
          success: false,
          message: 'Validation failed.',
          errors: [{ field: 'description', message: 'Description is required.' }],
        },
      }),
    );

    expect(error).toEqual({
      status: 400,
      message: 'Validation failed.',
      fieldErrors: { description: 'Description is required.' },
    });
    expect(firstMessage(error)).toBe('Description is required.');
  });

  it('reports a network failure with the network text', () => {
    const error = toApiError(
      new HttpErrorResponse({ status: 0, error: new ProgressEvent('error') }),
    );

    expect(error.message).toBe(UI_TEXTS['error.network']);
  });

  it.each(['Not Found', '<html></html>', null, { unexpected: true }])(
    'uses the generic text for a body without a message: %s',
    (body) => {
      const error = toApiError(new HttpErrorResponse({ status: 405, error: body }));

      expect(error.message).toBe(UI_TEXTS['error.generic']);
      expect(error.fieldErrors).toEqual({});
    },
  );

  it('uses the generic text for something that is not an HTTP error', () => {
    expect(toApiError(new Error('boom')).message).toBe(UI_TEXTS['error.generic']);
  });

  it('takes the fallback of a status for a body without a message', () => {
    const fallbacks = { 401: 'Refused.' };
    const of = (body: unknown) =>
      toApiError(new HttpErrorResponse({ status: 401, error: body }), fallbacks).message;

    expect(of('plain text')).toBe('Refused.');
    expect(of({ message: 'From the API.' })).toBe('From the API.');
  });

  const asBytes = (text: string) => new Uint8Array(new TextEncoder().encode(text)).buffer;

  it('reads an error body that arrived as bytes, as a file request receives it', () => {
    const body = { message: 'Too many tasks.', errors: [{ field: 'search', message: 'Long.' }] };
    const error = toApiError(
      new HttpErrorResponse({ status: 422, error: asBytes(JSON.stringify(body)) }),
    );

    expect(error).toEqual({
      status: 422,
      message: 'Too many tasks.',
      fieldErrors: { search: 'Long.' },
    });
  });

  it.each(['', 'Not Found', 'null', '<html></html>'])(
    'uses the generic text for bytes that are not an error: "%s"',
    (text) => {
      const error = toApiError(new HttpErrorResponse({ status: 500, error: asBytes(text) }));

      expect(error.message).toBe(UI_TEXTS['error.generic']);
    },
  );
});
