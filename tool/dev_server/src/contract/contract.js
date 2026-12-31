// The YAML as something to ask: which operation a request is, whether a
// request or an answer follows it, and what it gives as an example. Nothing
// here knows what an operation does.

import { readFileSync } from 'node:fs';
import Ajv from 'ajv/dist/2020.js';
import { parse } from 'yaml';

const METHODS = ['get', 'post', 'put', 'patch', 'delete'];
const JSON_TYPE = 'application/json';
export const FORM_TYPE = 'multipart/form-data';
const ROOT = 'https://contract.local/';

export function loadContract(path) {
  return new Contract(readFileSync(path, 'utf8'));
}

export class Contract {
  #document;
  #operations;
  #bodies;
  #texts;

  constructor(source) {
    this.source = source;
    this.#document = parse(source);
    // The document holds more than schemas, which strict mode turns down.
    const options = { strict: false, allErrors: true, validateFormats: false };
    this.#bodies = new Ajv(options);
    // A header, a query and a form's field are text on the wire, whatever
    // their type.
    this.#texts = new Ajv({ ...options, coerceTypes: true });
    const schema = { ...this.#document, $id: ROOT };
    this.#bodies.addSchema(schema);
    this.#texts.addSchema(schema);
    this.#operations = this.#readOperations();
  }

  get title() {
    return this.#document.info.title;
  }

  get version() {
    return this.#document.info.version;
  }

  get operations() {
    return this.#operations;
  }

  /// Every error the YAML lists under "Errors": `{ status, code }`.
  get errors() {
    const rows = this.#document.info.description.matchAll(
      /^\| (\d{3}) \| `(\w+)` \|/gm,
    );
    return [...rows].map(([, status, code]) => ({ status: Number(status), code }));
  }

  /// The operation of `method` on `path` with the values in the path, or null.
  find(method, path) {
    for (const operation of this.#operations) {
      if (operation.method !== method.toLowerCase()) continue;
      const match = operation.pattern.exec(path);
      if (match) return { operation, params: decoded(match.groups) };
    }
    return null;
  }

  /// What is wrong with a request, in words; null when it follows the YAML.
  requestProblem(operation, { headers, query, params, body }) {
    const values = { header: headers, query, path: params };
    for (const { pointer, parameter } of operation.parameters) {
      const name = parameter.in === 'header' ? parameter.name.toLowerCase() : parameter.name;
      const value = values[parameter.in][name];
      if (value === undefined) {
        if (parameter.required) return `${parameter.in} ${parameter.name} is missing`;
        continue;
      }
      const problem = this.#problem(this.#texts, `${pointer}/schema`, value);
      if (problem) return `${parameter.in} ${parameter.name} ${problem}`;
    }
    if (!operation.bodyType) return null;
    const isForm = operation.bodyType === FORM_TYPE;
    return this.#problem(
      isForm ? this.#texts : this.#bodies,
      `${operation.pointer}/requestBody/content/${escaped(operation.bodyType)}/schema`,
      isForm ? withoutFiles(body) : body,
    );
  }

  /// What is wrong with an answer, in words; null when it follows the YAML.
  answerProblem(operation, { status, body, headers = {} }) {
    const listed = operation.responses[status];
    if (!listed) return `status ${status} is not one of ${operation.id}`;
    const pointer = this.#answerPointer(operation, status);
    const { content, headers: wanted = {} } = this.#at(pointer);
    const missing = Object.keys(wanted).find(
      (name) => wanted[name].required && headers[name.toLowerCase()] === undefined,
    );
    if (missing) return `header ${missing} is missing`;
    if (!content) return body === undefined ? null : `${status} has no body`;
    return this.#problem(
      this.#bodies,
      `${pointer}/content/${escaped(JSON_TYPE)}/schema`,
      body,
    );
  }

  /// What an operation answers when all went well, as the YAML gives it:
  /// `{ hasBody, example }`. An `example` of `undefined` is one the YAML lacks.
  exampleOf(operation) {
    const { content } = this.#at(this.#answerPointer(operation, operation.success));
    if (!content) return { hasBody: false };
    const { example, examples = {} } = content[JSON_TYPE];
    const [first] = Object.values(examples);
    const named = first?.$ref ? this.#at(first.$ref.slice(1)) : first;
    return { hasBody: true, example: structuredClone(example ?? named?.value) };
  }

  #answerPointer(operation, status) {
    return operation.responses[status].$ref?.slice(1) ?? `${operation.pointer}/responses/${status}`;
  }

  #readOperations() {
    // No path yet leaves `paths` empty.
    return Object.entries(this.#document.paths ?? {}).flatMap(([path, item]) =>
      METHODS.filter((method) => item[method]).map((method) => {
        const pointer = `/paths/${escaped(path)}`;
        const { operationId, parameters, requestBody, responses } = item[method];
        return {
          id: operationId,
          method,
          path,
          pattern: patternOf(path),
          pointer: `${pointer}/${method}`,
          parameters: [
            ...this.#readParameters(item.parameters, pointer),
            ...this.#readParameters(parameters, `${pointer}/${method}`),
          ],
          // Every request has one way to be written, or no body.
          bodyType: Object.keys(requestBody?.content ?? {})[0] ?? null,
          responses,
          success: Number(Object.keys(responses).find((status) => status.startsWith('2'))),
        };
      }),
    );
  }

  #readParameters(parameters = [], pointer) {
    return parameters.map((parameter, index) =>
      parameter.$ref
        ? { pointer: parameter.$ref.slice(1), parameter: this.#at(parameter.$ref.slice(1)) }
        : { pointer: `${pointer}/parameters/${index}`, parameter },
    );
  }

  /// What the document holds at a JSON pointer.
  #at(pointer) {
    return pointer
      .split('/')
      .slice(1)
      .reduce((node, part) => node[part.replaceAll('~1', '/').replaceAll('~0', '~')], this.#document);
  }

  #problem(ajv, pointer, value) {
    const reference = `${ROOT}#${pointer.split('/').map(encodeURIComponent).join('/')}`;
    const validate = ajv.getSchema(reference);
    if (validate(value)) return null;
    return validate.errors
      .map((error) => `${error.instancePath || 'it'} ${error.message}`)
      .join('; ');
  }
}

/// A file has no rules of its own in a schema: it counts as some text.
const withoutFiles = (form) =>
  Object.fromEntries(Object.entries(form ?? {}).map(([name, value]) => [name, value?.bytes ? 'a file' : value]));

const escaped = (part) => part.replaceAll('~', '~0').replaceAll('/', '~1');

const patternOf = (path) =>
  new RegExp(`^${path.replaceAll(/\{(\w+)\}/g, '(?<$1>[^/]+)')}$`);

const decoded = (groups = {}) =>
  Object.fromEntries(
    Object.entries(groups).map(([name, value]) => [name, decodeURIComponent(value)]),
  );
