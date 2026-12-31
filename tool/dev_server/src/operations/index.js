// The operations with code of their own, by `operationId`: a function from
// `{ uid, params, query, body }` to the body of the answer. Any other is
// answered with its example in the YAML. A new group is a file and a line.

import { sampleItemOperations } from './sample_items.js';

export const buildOperations = (services) => ({
  ...sampleItemOperations(services),
});
