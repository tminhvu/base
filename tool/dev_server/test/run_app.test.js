// The start script, with a stand-in for `flutter` that only says what it was
// asked.

import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { chmodSync, existsSync, mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { delimiter, join } from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';

const run = promisify(execFile);
const SCRIPT = fileURLToPath(new URL('../run_app.sh', import.meta.url));
const APP = fileURLToPath(new URL('../../..', import.meta.url));

/// What the script asked `flutter`, and all it said.
async function start(port, ...args) {
  const bin = mkdtempSync(join(tmpdir(), 'run_app-'));
  for (const [name, does] of [['flutter', 'echo "FLUTTER $*"'], ['adb', ':']]) {
    writeFileSync(join(bin, name), `#!/bin/sh\n${does}\n`);
    chmodSync(join(bin, name), 0o755);
  }
  const { stdout } = await run('bash', [SCRIPT, ...args], {
    env: { ...process.env, PATH: `${bin}${delimiter}${process.env.PATH}`, PORT: String(port) },
  });
  return { asked: /^FLUTTER (.*)$/m.exec(stdout)?.[1].split(' '), stdout };
}

const isUp = (port) => fetch(`http://localhost:${port}/control/state`).then(() => true, () => false);

test('it runs the dev app on the server, and stops the server after it', { skip: process.platform === 'win32' }, async () => {
  const { asked } = await start(4391, '--as', 'lan', '-d', 'emulator-5554');
  assert.deepEqual(asked, [
    'run', '--flavor', 'dev', '-t', 'lib/main_dev.dart',
    '--dart-define=DEV_SERVER_URL=http://localhost:4391', '--dart-define=DEV_SERVER_USER=lan',
    '-d', 'emulator-5554',
  ]);
  assert.ok(existsSync(join(APP, asked[4])), `${asked[4]} is not there`);
  assert.equal(await isUp(4391), false);
});

test('a name the server would not take is refused', { skip: process.platform === 'win32' }, async () => {
  await assert.rejects(start(4392, '--as', 'Lan Anh'), /--as takes a name/);
});
