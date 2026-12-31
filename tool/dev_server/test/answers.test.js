import assert from 'node:assert/strict';
import { test } from 'node:test';
import { startServer } from './support.js';

test('an operation without code answers with its example, and its own status', async (t) => {
  const { call } = await startServer(t);
  const list = await call('GET', '/v1/orders');
  assert.equal(list.status, 200);
  assert.equal(list.body.items[0].id, 'a1');
  const gone = await call('DELETE', '/v1/orders/a1');
  assert.deepEqual([gone.status, gone.text], [204, '']);
});

test('a write answers with what was sent, where the YAML lets it', async (t) => {
  const { call } = await startServer(t);
  const { status, body } = await call('POST', '/v1/orders', { id: 'b2', note: 'Ring twice' });
  assert.equal(status, 201);
  assert.deepEqual([body.id, body.note, body.state], ['b2', 'Ring twice', 'open']);
  // `total` is a text in the request and a number in the answer.
  const other = await call('POST', '/v1/orders', { id: 'b2', total: '12' });
  assert.deepEqual([other.body.id, other.body.total], ['a1', 12.5]);
});

test('one with neither says what to add', async (t) => {
  const { call } = await startServer(t);
  const { status, body } = await call('GET', '/v1/orders/a1');
  assert.equal(status, 503);
  assert.match(body.message, /getOrder has no example in the YAML/);
});

const ORDER = { state: 'open', total: 1, note: null, payment: { kind: 'cash' } };

test('a write sent again gets the answer of the first and does nothing', async (t) => {
  let made = 0;
  const { call } = await startServer(t, {
    operations: { createOrder: ({ body }) => ({ ...ORDER, id: body.id, total: ++made }) },
  });
  const first = await call('POST', '/v1/orders', { id: 'a1' });
  const again = await call('POST', '/v1/orders', { id: 'a1', note: 'Other' });
  assert.deepEqual(again.body, first.body);
  // Another user's, and another id, are others.
  assert.equal((await call('POST', '/v1/orders', { id: 'a1' }, { as: 'minh' })).body.total, 2);
  assert.equal((await call('POST', '/v1/orders', { id: 'a2' })).body.total, 3);
});

test('two at the same moment count as one', async (t) => {
  let made = 0;
  const { call } = await startServer(t, {
    operations: {
      async createOrder({ body }) {
        await new Promise((done) => setTimeout(done, 50));
        return { ...ORDER, id: body.id, total: ++made };
      },
    },
  });
  const both = await Promise.all([1, 2].map(() => call('POST', '/v1/orders', { id: 'a1' })));
  assert.deepEqual(both.map(({ body }) => body.total), [1, 1]);
});

test('one that failed counts as new when it is sent again', async (t) => {
  let tries = 0;
  const { call } = await startServer(t, {
    operations: {
      createOrder({ body }) {
        if (++tries === 1) throw new Error('broken');
        return { ...ORDER, id: body.id };
      },
    },
  });
  assert.equal((await call('POST', '/v1/orders', { id: 'a1' })).status, 500);
  assert.equal((await call('POST', '/v1/orders', { id: 'a1' })).status, 201);
});
