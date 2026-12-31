// A server for one test: in memory and on a free port. It answers the small
// YAML of the tests unless given the app's own.

import { once } from 'node:events';
import { buildApp } from '../src/app.js';
import { loadContract } from '../src/contract/contract.js';
import { openDatabase } from '../src/store/database.js';

const yamlAt = (path) => loadContract(new URL(path, import.meta.url));

export const fixture = yamlAt('../../../test/support/contract/fixture.openapi.yaml');
export const appContract = yamlAt('../../../api.openapi.yaml');

const HEADERS = { 'x-app-build': '1', 'x-app-platform': 'android' };

export async function startServer(t, options = {}) {
  const log = [];
  const server = buildApp({
    contract: fixture,
    operations: {},
    database: openDatabase(':memory:'),
    log: (line) => log.push(line),
    ...options,
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => server.close());
  const address = `http://127.0.0.1:${server.address().port}`;

  async function request(path, { as = 'lan', headers = {}, ...rest }) {
    const response = await fetch(address + path, {
      ...rest,
      headers: { ...HEADERS, authorization: `Bearer dev-${as}`, ...headers },
    });
    const text = await response.text();
    const isJson = response.headers.get('content-type')?.includes('json');
    return { status: response.status, headers: response.headers, text, body: text && isJson ? JSON.parse(text) : null };
  }

  /// `{ status, body, text, headers }` of a request, in the name of `as`.
  const call = (method, path, body, { as, headers } = {}) =>
    request(path, {
      method,
      as,
      headers: { 'content-type': 'application/json', ...headers },
      body: body === undefined ? undefined : JSON.stringify(body),
    });

  return {
    log,
    call,
    /// A form, whose type `fetch` writes itself.
    send: (path, form) => request(path, { method: 'POST', body: form }),
    control: (action, body) => call('POST', `/control/${action}`, body),
  };
}
