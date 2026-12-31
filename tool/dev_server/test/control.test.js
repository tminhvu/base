import assert from 'node:assert/strict';
import { test } from 'node:test';
import { startServer } from './support.js';

test('a request fails as chosen until it is set back', async (t) => {
  const { call, control } = await startServer(t);
  await control('fault', { operationId: 'listOrders', code: 'unavailable', delaySeconds: 0 });
  const { status, body, headers } = await call('GET', '/v1/orders');
  assert.deepEqual([status, body.code, headers.get('retry-after')], [503, 'unavailable', '5']);
  await control('fault', { operationId: 'listOrders', code: null, delaySeconds: 0 });
  assert.equal((await call('GET', '/v1/orders')).status, 200);
});

test('a slow one is late by the seconds chosen', async (t) => {
  const { call, control } = await startServer(t);
  await control('fault', { operationId: 'listOrders', code: null, delaySeconds: 0.2 });
  const startedAt = performance.now();
  assert.equal((await call('GET', '/v1/orders')).status, 200);
  assert.ok(performance.now() - startedAt >= 195);
});

test('the page shows each request, what answers it and how it can fail', async (t) => {
  const { call } = await startServer(t, { operations: { deleteOrder: () => undefined } });
  assert.match((await call('GET', '/control')).text, /dev server/);
  const { body: { title, version, operations } } = await call('GET', '/control/state');
  assert.deepEqual([title, version], ['Fixture API', '9.9.9']);
  assert.deepEqual(Object.fromEntries(operations.map(({ id, answersBy }) => [id, answersBy])), {
    listOrders: 'example', createOrder: 'example', getOrder: 'nothing', deleteOrder: 'code', addPhoto: 'example',
  });
  const create = operations.find(({ id }) => id === 'createOrder');
  assert.deepEqual(create.errors.map(({ code }) => code), ['badRequest', 'alreadyPaid', 'cancelled']);
});

test('a change that makes no sense is refused', async (t) => {
  const { control } = await startServer(t);
  const bad = [
    { operationId: 'flyAway', code: null, delaySeconds: 0 },
    { operationId: 'listOrders', code: 'alreadyPaid', delaySeconds: 0 },
    { operationId: 'listOrders', code: null, delaySeconds: 9999 },
  ];
  for (const body of bad) assert.equal((await control('fault', body)).status, 400, JSON.stringify(body));
  assert.equal((await control('constructor', {})).status, 404);
});

test('no other site can change the server', async (t) => {
  const { call, control } = await startServer(t);
  const change = { operationId: 'listOrders', code: 'unavailable', delaySeconds: 0 };
  assert.equal((await call('POST', '/control/fault', change, { headers: { 'content-type': 'text/plain' } })).status, 404);
  assert.equal((await control('fault', change)).headers.get('access-control-allow-origin'), null);
});
