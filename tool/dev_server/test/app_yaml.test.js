// The app's own YAML is sound: a mistake in it is told here, not by the app.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Contract } from '../src/contract/contract.js';
import { listedError } from '../src/http/api_error.js';
import { appContract as contract, startServer } from './support.js';

test('every operation has a name of its own and an answer for when all goes well', () => {
  const ids = contract.operations.map(({ id }) => id);
  assert.ok(ids.every(Boolean), 'an operation has no operationId');
  assert.deepEqual(ids, [...new Set(ids)]);
  for (const { id, success } of contract.operations) assert.ok(success, `${id} has no 2xx`);
});

test('every example follows its own schema', () => {
  for (const operation of contract.operations) {
    const { hasBody, example } = contract.exampleOf(operation);
    if (hasBody && example === undefined) continue;
    const problem = contract.answerProblem(operation, { status: operation.success, body: example });
    assert.equal(problem, null, `${operation.id}: ${problem}`);
  }
});

test('a YAML with no operation yet is one too', () => {
  const empty = new Contract('openapi: 3.1.0\ninfo: { title: New, version: 1.0.0, description: "" }\npaths:\n');
  assert.deepEqual(empty.operations, []);
});

test('every operation has an example or code, so the app gets an answer', async (t) => {
  const { call } = await startServer(t, { contract, operations: undefined });
  const { body: { operations } } = await call('GET', '/control/state');
  assert.deepEqual(operations.filter(({ answersBy }) => answersBy === 'nothing').map(({ id }) => id), []);
});

test('every error an operation can have is in the table under "Errors"', () => {
  assert.ok(contract.errors.length > 0, 'the table is missing, or is written in another way');
  for (const operation of contract.operations) {
    const failures = Object.keys(operation.responses).filter((status) => status >= '4').map(Number);
    for (const status of failures) {
      const listed = contract.errors.filter((error) => error.status === status);
      assert.ok(listed.length > 0, `${operation.id} answers ${status}, which the table lacks`);
      for (const error of listed) {
        const answer = { status, body: listedError(error).body, headers: { 'retry-after': '5' } };
        assert.equal(contract.answerProblem(operation, answer), null, `${operation.id} ${error.code}`);
      }
    }
  }
});
