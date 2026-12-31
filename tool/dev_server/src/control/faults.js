// What the control page makes go wrong: an operation that answers late, or
// with an error. Kept in memory, so a new start is a healthy server.

import { setTimeout as wait } from 'node:timers/promises';
import { listedError } from '../http/api_error.js';

const NONE = { error: null, delaySeconds: 0 };

export class Faults {
  #faults = new Map();

  of(operationId) {
    return this.#faults.get(operationId) ?? NONE;
  }

  set(operationId, { error, delaySeconds }) {
    this.#faults.set(operationId, { error, delaySeconds });
  }

  /// Waits, then throws, as chosen for the operation.
  async meet(operationId) {
    const { error, delaySeconds } = this.of(operationId);
    if (delaySeconds > 0) await wait(delaySeconds * 1000);
    if (error) throw listedError(error);
  }
}
