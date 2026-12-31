// EXAMPLE: the test of the sample's operations. Delete it with the sample
// feature.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { appContract, startServer } from './support.js';

const idOf = (n) => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const itemOf = (n) => ({ id: idOf(n), name: `Item ${n}`, createdAt: '2026-12-30T21:04:00+07:00' });
const start = (t) => startServer(t, { contract: appContract, operations: undefined });

test('what was added is in the list, the newest first, and only its user’s', async (t) => {
  const { call } = await start(t);
  for (const n of [1, 2]) assert.deepEqual((await call('POST', '/v1/sample-items', itemOf(n))).body, itemOf(n));
  assert.deepEqual((await call('GET', '/v1/sample-items')).body, { items: [itemOf(2), itemOf(1)], nextCursor: null });
  assert.deepEqual((await call('GET', '/v1/sample-items', undefined, { as: 'minh' })).body.items, []);
});

test('one sent again is there once', async (t) => {
  const { call } = await start(t);
  for (let i = 0; i < 2; i++) assert.equal((await call('POST', '/v1/sample-items', itemOf(1))).status, 200);
  assert.equal((await call('GET', '/v1/sample-items')).body.items.length, 1);
});

test('the pages hold each item once, also when one is added meanwhile', async (t) => {
  const { call } = await start(t);
  for (let n = 1; n <= 45; n++) await call('POST', '/v1/sample-items', itemOf(n));
  const names = [];
  const sizes = [];
  for (let cursor = ''; cursor !== null;) {
    if (cursor) await call('POST', '/v1/sample-items', itemOf(100 + sizes.length));
    const { body } = await call('GET', `/v1/sample-items${cursor && `?cursor=${cursor}`}`);
    names.push(...body.items.map(({ name }) => name));
    sizes.push(body.items.length);
    cursor = body.nextCursor;
  }
  assert.deepEqual(sizes, [20, 20, 5]);
  assert.equal(new Set(names).size, 45);
});
