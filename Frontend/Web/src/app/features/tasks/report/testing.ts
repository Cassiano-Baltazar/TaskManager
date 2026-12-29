import { TestRequest } from '@angular/common/http/testing';

export const bytes = (text: string): ArrayBuffer => {
  const encoded = new TextEncoder().encode(text);
  const buffer = new ArrayBuffer(encoded.length);
  new Uint8Array(buffer).set(encoded);
  return buffer;
};

/** An error of the report: the body is JSON, but it arrives as bytes, as the request asked. */
export const failReport = (
  request: TestRequest,
  status: number,
  message: string,
  errors: readonly { field: string; message: string }[] = [],
) =>
  request.flush(bytes(JSON.stringify({ success: false, message, errors })), {
    status,
    statusText: 'x',
  });

/** jsdom has no object URLs; these count what would be created and revoked. */
export function fakeObjectUrls() {
  let last = 0;
  const create = vi.fn<(blob: Blob) => string>(() => `blob:report-${++last}`);
  const revoke = vi.fn<(url: string) => void>();
  const original = { create: URL.createObjectURL, revoke: URL.revokeObjectURL };
  URL.createObjectURL = create as typeof URL.createObjectURL;
  URL.revokeObjectURL = revoke;
  const restore = () => {
    URL.createObjectURL = original.create;
    URL.revokeObjectURL = original.revoke;
  };
  return { create, revoke, restore };
}
