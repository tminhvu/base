// What the server answers for each operation of the YAML: what its code in
// this folder makes, else the example the YAML gives. So an operation just
// written in the YAML is answered at once.

/// `operations` are the ones with code, by `operationId`. `repeats` keeps
/// what their writes were answered.
export function buildAnswers({ contract, operations, repeats }) {
  return (operation) => {
    const code = operations[operation.id];
    if (code) return isWrite(operation) ? onceFor(operation, code, repeats) : code;
    const { hasBody, example } = contract.exampleOf(operation);
    if (!hasBody) return () => undefined;
    if (example === undefined) return undefined;
    return ({ body }) => (isWrite(operation) ? asSent(contract, operation, example, body) : example);
  };
}

const isWrite = ({ method }) => method !== 'get';

/// "Every write can be sent again": a repeat, known by its id, gets the
/// answer of the first.
const onceFor = (operation, code, repeats) => (request) => {
  const id = request.body?.id;
  if (id === undefined) return code(request);
  return repeats.once({ uid: request.uid, operation: operation.id, id }, () => code(request));
};

/// The example with what the app sent in place of its own fields, as a real
/// answer has it, unless the YAML wants them otherwise.
function asSent(contract, operation, example, sent) {
  if (!isObject(example) || !isObject(sent)) return example;
  const shared = Object.entries(sent).filter(([name]) => Object.hasOwn(example, name));
  const answer = { ...example, ...Object.fromEntries(shared) };
  return contract.answerProblem(operation, { status: operation.success, body: answer }) ? example : answer;
}

const isObject = (value) => typeof value === 'object' && value !== null && !Array.isArray(value);
