// The control page's own calls: what it shows, and what it changes. They are
// no part of the YAML.

import { readFileSync } from 'node:fs';
import { badRequest, notFound } from '../http/api_error.js';

const PAGE = readFileSync(new URL('./page.html', import.meta.url), 'utf8');
const LONGEST_DELAY_SECONDS = 120;

export class Control {
  #contract;
  #operations;
  #faults;

  constructor({ contract, operations, faults }) {
    this.#contract = contract;
    this.#operations = operations;
    this.#faults = faults;
  }

  get page() {
    return PAGE;
  }

  state() {
    return {
      title: this.#contract.title,
      version: this.#contract.version,
      operations: this.#contract.operations.map((operation) => ({
        id: operation.id,
        method: operation.method.toUpperCase(),
        path: operation.path,
        answersBy: this.#answersBy(operation),
        errors: this.#errorsOf(operation),
        fault: this.#faults.of(operation.id),
      })),
    };
  }

  /// Does what the page asks with `action`, and answers the new state.
  change(action, body) {
    const changes = { fault: () => this.#setFault(body) };
    if (!Object.hasOwn(changes, action)) throw notFound('No such change');
    changes[action]();
    return this.state();
  }

  #setFault({ operationId, code, delaySeconds }) {
    const operation = this.#contract.operations.find(({ id }) => id === operationId);
    demand(operation, 'No such operation');
    const error = code === null ? null : this.#errorsOf(operation).find((listed) => listed.code === code);
    demand(error !== undefined, `${operationId} never answers ${code}`);
    demand(delaySeconds >= 0 && delaySeconds <= LONGEST_DELAY_SECONDS, `A delay is 0 to ${LONGEST_DELAY_SECONDS} seconds`);
    this.#faults.set(operationId, { error, delaySeconds });
  }

  /// `code`, `example`, or `nothing` for one that lacks both.
  #answersBy(operation) {
    if (Object.hasOwn(this.#operations, operation.id)) return 'code';
    const { hasBody, example } = this.#contract.exampleOf(operation);
    return !hasBody || example !== undefined ? 'example' : 'nothing';
  }

  #errorsOf(operation) {
    return this.#contract.errors.filter(({ status }) => operation.responses[status]);
  }
}

function demand(holds, message) {
  if (!holds) throw badRequest(message);
}
