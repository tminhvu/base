// `npm start`, with `-- --lan` to be reached over the Wi-Fi,
// `-- --port 5000` for another port, and `-- --fresh` for a server that keeps
// nothing, as the app's tests want it.

import { mkdirSync } from 'node:fs';
import { networkInterfaces } from 'node:os';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';
import { buildApp } from './app.js';
import { loadContract } from './contract/contract.js';
import { openDatabase } from './store/database.js';

const at = (path) => fileURLToPath(new URL(path, import.meta.url));

const { values: { lan, port, fresh } } = parseArgs({
  options: {
    lan: { type: 'boolean', default: false },
    port: { type: 'string', default: '4010' },
    fresh: { type: 'boolean', default: false },
  },
});

mkdirSync(at('../data'), { recursive: true });
const contract = loadContract(at('../../../api.openapi.yaml'));
const server = buildApp({
  contract,
  database: openDatabase(fresh ? ':memory:' : at('../data/dev_server.db')),
});

server.on('error', (error) => {
  console.error(error.code === 'EADDRINUSE' ? `Port ${port} is taken. Try: npm start -- --port 4011` : error);
  process.exitCode = 1;
});

// Only this computer reaches it unless asked: it has no real sign-in.
server.listen(Number(port), lan ? '0.0.0.0' : '127.0.0.1', () => {
  // Not `port`, which may be 0: any free one.
  const { port: taken } = server.address();
  console.log(`The dev server answers ${contract.title} ${contract.version}`);
  console.log(`  Control page   http://localhost:${taken}/control`);
  console.log(`  For the app    http://localhost:${taken}   (Android: adb reverse tcp:${taken} tcp:${taken})`);
  for (const address of lan ? wifiAddresses() : []) {
    console.log(`  Over the Wi-Fi http://${address}:${taken}`);
  }
});

const wifiAddresses = () =>
  Object.values(networkInterfaces())
    .flat()
    .filter(({ family, internal }) => family === 'IPv4' && !internal)
    .map(({ address }) => address);
