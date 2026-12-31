import assert from 'node:assert/strict';
import { test } from 'node:test';
import { startServer } from './support.js';

test('a request without a token of this server is turned away', async (t) => {
  const { call } = await startServer(t);
  for (const authorization of ['', 'Bearer something', 'dev-lan']) {
    const { status, body } = await call('GET', '/v1/orders', undefined, { headers: { authorization } });
    assert.equal(status, 401);
    assert.equal(body.code, 'tokenInvalid');
  }
});

test('a request that breaks the YAML is a 400 that says where', async (t) => {
  const { call } = await startServer(t);
  const noId = await call('POST', '/v1/orders', { note: 'Hi' });
  assert.equal(noId.status, 400);
  assert.match(noId.body.message, /'id'/);
  const noBuild = await call('POST', '/v1/orders', { id: 'a1' }, { headers: { 'x-app-build': '' } });
  assert.match(noBuild.body.message, /X-App-Build/);
  assert.match((await call('POST', '/v1/orders')).body.message, /must be object/);
});

test('a 400 the YAML does not list for an operation is told as its fault', async (t) => {
  const { call, log } = await startServer(t);
  const { status, body } = await call('GET', '/v1/orders?limit=99');
  assert.equal(status, 500);
  assert.match(body.message, /status 400 is not one of listOrders/);
  assert.match(log.join('\n'), /not one of listOrders/);
});

test('what is not in the YAML is not there', async (t) => {
  const { call } = await startServer(t);
  const { status, body } = await call('GET', '/v1/customers');
  assert.equal(status, 404);
  assert.match(body.message, /GET \/v1\/customers is not in the YAML/);
});

test('an answer that breaks the YAML never reaches the app', async (t) => {
  const { call } = await startServer(t, { operations: { listOrders: () => ({ items: 'none' }) } });
  const { status, body } = await call('GET', '/v1/orders');
  assert.equal(status, 500);
  assert.match(body.message, /listOrders breaks the YAML/);
});

test('a form comes with its fields and its file', async (t) => {
  const seen = [];
  const { send } = await startServer(t, { operations: { addPhoto: ({ params, body }) => { seen.push([params.orderId, body]); } } });
  const form = new FormData();
  form.set('caption', 'The box');
  form.set('photo', new Blob([Buffer.from([1, 2, 3])], { type: 'image/png' }), 'box.png');
  assert.equal((await send('/v1/orders/a1/photo', form)).status, 204);
  const [[orderId, { caption, photo }]] = seen;
  assert.deepEqual([orderId, caption, photo.type, [...photo.bytes]], ['a1', 'The box', 'image/png', [1, 2, 3]]);

  form.delete('photo');
  assert.match((await send('/v1/orders/a1/photo', form)).body.message, /'photo'/);
});

test('nothing the user sent is in the log', async (t) => {
  const { call, log } = await startServer(t);
  await call('POST', '/v1/orders', { id: 'a1', note: 'My secret' });
  await call('POST', '/v1/orders', { note: 'My secret' });
  assert.equal(log.length, 2);
  assert.doesNotMatch(log.join('\n'), /secret|dev-lan/);
});

test('Swagger can call the operations, and reads the YAML with this address', async (t) => {
  const { call } = await startServer(t);
  const { status, headers } = await call('OPTIONS', '/v1/orders');
  assert.equal(status, 204);
  assert.equal(headers.get('access-control-allow-origin'), '*');
  const yaml = await call('GET', '/openapi.yaml');
  assert.match(yaml.text, /^servers:\n {2}- url: http:\/\/127\.0\.0\.1:\d+\n\npaths:/m);
  assert.doesNotMatch(yaml.text, /fixture\.example\.com/);
});
