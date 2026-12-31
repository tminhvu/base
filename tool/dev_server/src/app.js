// Puts the server together. `main.js` gives it the real pieces, a test its
// own YAML, operations and database.

import { Control } from './control/control.js';
import { Faults } from './control/faults.js';
import { buildServer } from './http/server.js';
import { buildAnswers } from './operations/answers_of.js';
import { buildOperations } from './operations/index.js';
import { Repeats } from './store/repeats.js';
import { SampleItems } from './store/sample_items.js';

export function buildApp({ contract, database, operations = operationsOver(database), log = console.log }) {
  const faults = new Faults();
  return buildServer({
    contract,
    answersOf: buildAnswers({ contract, operations, repeats: new Repeats(database) }),
    faults,
    control: new Control({ contract, operations, faults }),
    log,
  });
}

/// The app's own operations, each with the stores it needs.
const operationsOver = (database) => buildOperations({
  sampleItems: new SampleItems(database),
});
