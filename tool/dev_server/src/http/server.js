// From a request to its answer. Every operation passes the same steps: who
// asks, does the request follow the YAML, what the control page made go
// wrong, the operation itself, and does the answer follow the YAML.

import { createServer } from 'node:http';
import { FORM_TYPE } from '../contract/contract.js';
import { ApiError, badRequest, notFound, unavailable } from './api_error.js';
import { userOf } from './sign_in.js';

const LARGEST_BODY = 20 * 1024 * 1024;
const RETRY_AFTER_SECONDS = 5;

/// So a page like Swagger's can call the operations. Not for the control
/// page's calls: no other site changes this server.
const OPEN_TO_PAGES = {
  'access-control-allow-origin': '*',
  'access-control-allow-headers': '*, authorization',
  'access-control-allow-methods': 'GET, POST, PUT, PATCH, DELETE',
};

/// `answersOf` gives what an operation answers: `(request) => body`, or
/// nothing for one this server can't answer.
export function buildServer({ contract, answersOf, faults, control, log }) {
  /// The answer of an operation, an error of the YAML included.
  async function answerOperation(request) {
    const found = contract.find(request.method, request.url.pathname);
    if (!found) throw notFound(`${request.method} ${request.url.pathname} is not in the YAML`);
    const { operation, params } = found;
    let answer;
    try {
      answer = { status: operation.success, body: await perform(operation, params, request) };
    } catch (error) {
      if (!(error instanceof ApiError)) throw error;
      answer = { status: error.status, body: error.body, headers: retryAfterOf(error) };
    }
    demandContract(operation, answer);
    return answer;
  }

  async function perform(operation, params, { url, headers, body }) {
    const uid = userOf(headers);
    const request = {
      params,
      query: Object.fromEntries(url.searchParams),
      body: await readBody(operation.bodyType, headers, body),
    };
    const problem = contract.requestProblem(operation, { ...request, headers });
    if (problem) throw badRequest(problem);

    await faults.meet(operation.id);
    const work = answersOf(operation);
    if (!work) throw unavailable(`${operation.id} has no example in the YAML, and no code in src/operations/`);
    return work({ ...request, uid });
  }

  /// An answer that breaks the YAML is this server's fault, and must not
  /// teach the app something the real one won't do.
  function demandContract(operation, answer) {
    const problem = contract.answerProblem(operation, answer);
    if (problem) throw new Error(`${operation.id} breaks the YAML: ${problem}`);
  }

  function answerControl({ method, url, headers, body }) {
    if (method === 'GET' && url.pathname === '/control') {
      return { status: 200, type: 'text/html; charset=utf-8', text: control.page };
    }
    if (method === 'GET' && url.pathname === '/control/state') {
      return { status: 200, body: control.state() };
    }
    // A form of another site can't send JSON without asking first.
    if (method !== 'POST' || !headers['content-type']?.startsWith('application/json')) {
      throw notFound('No such page');
    }
    return { status: 200, body: control.change(url.pathname.slice('/control/'.length), jsonOf(body)) };
  }

  async function route(request) {
    const { method, url } = request;
    if (url.pathname.startsWith('/control')) return answerControl(request);
    if (method === 'OPTIONS') return { status: 204, headers: OPEN_TO_PAGES };
    if (method === 'GET' && url.pathname === '/openapi.yaml') {
      return { status: 200, type: 'text/yaml; charset=utf-8', headers: OPEN_TO_PAGES, text: pointedAt(contract.source, url.origin) };
    }
    const answer = await answerOperation(request).catch(answerOf);
    return { ...answer, headers: { ...OPEN_TO_PAGES, ...answer.headers } };
  }

  function answerOf(error) {
    if (error instanceof ApiError) return { status: error.status, body: error.body };
    log(`!! ${error.stack}`);
    return { status: 500, body: { code: 'devServerFault', message: error.message } };
  }

  return createServer(async (incoming, response) => {
    const startedAt = performance.now();
    const url = new URL(incoming.url, `http://${incoming.headers.host ?? 'localhost'}`);
    let result;
    try {
      const body = await bodyOf(incoming);
      result = await route({ method: incoming.method, url, headers: incoming.headers, body });
    } catch (error) {
      result = answerOf(error);
    }
    const text = result.text ?? (result.body === undefined ? undefined : JSON.stringify(result.body));
    response.writeHead(result.status, {
      ...result.headers,
      ...(text === undefined ? {} : { 'content-type': result.type ?? 'application/json' }),
    });
    response.end(text);
    // Never what was sent, as the YAML asks of the real one.
    const code = result.status >= 400 ? ` ${result.body.code}` : '';
    if (!url.pathname.startsWith('/control')) {
      log(`${incoming.method} ${url.pathname} ${result.status}${code} ${Math.round(performance.now() - startedAt)} ms`);
    }
  });
}

async function readBody(type, headers, body) {
  if (type === FORM_TYPE) return formOf(headers, body);
  return jsonOf(body);
}

/// The fields of a form by name, a file as its `{ type, bytes }`.
async function formOf(headers, body) {
  let form;
  try {
    form = await new Response(body, { headers: { 'content-type': headers['content-type'] } }).formData();
  } catch {
    throw badRequest('The body is not a form');
  }
  const fields = {};
  for (const [name, value] of form) {
    fields[name] = typeof value === 'string'
      ? value
      : { type: value.type, bytes: Buffer.from(await value.arrayBuffer()) };
  }
  return fields;
}

async function bodyOf(incoming) {
  const chunks = [];
  let size = 0;
  for await (const chunk of incoming) {
    size += chunk.length;
    if (size > LARGEST_BODY) throw badRequest('The body is too large');
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}

function jsonOf(body) {
  if (body.length === 0) return undefined;
  try {
    return JSON.parse(body.toString('utf8'));
  } catch {
    throw badRequest('The body is not JSON');
  }
}

const retryAfterOf = ({ status }) =>
  status === 429 || status === 503 ? { 'retry-after': String(RETRY_AFTER_SECONDS) } : {};

/// The YAML with this server as its only address, for Swagger's "Try it out".
const pointedAt = (source, origin) =>
  source.replace(/^servers:\n(?:[ -].*\n)+/m, `servers:\n  - url: ${origin}\n`);
