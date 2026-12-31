# Dev server

A local Node server that answers `api.openapi.yaml`, so the app runs over a real
network before its backend exists. It is a testing tool, not a model for the
backend: the YAML alone says what the backend answers.

## Start it

Node 24 or newer, once `flutter pub get` has run in the app. One script starts
the server, connects every Android phone and emulator, and runs the dev app on
it:

```bash
tool/dev_server/run_app.sh
```

| Add | For |
|---|---|
| `-d <device>` | one device, as for `flutter run`, which gets everything the script does not know |
| `--as lan` | being the user `lan`. Two phones with one name are one user, so what is done on one shows on the other |
| `--lan` | a phone on the same Wi-Fi, an iPhone among them. Anyone on the network can then reach the server, as its sign-in is a pretend one |
| `--server-only` | the server and the connection, to run the app some other way with the `--dart-define` it prints |

The server stops with the script, unless it was running before. Its log is
`data/server.log`. `PORT=4011` in front takes another port than 4010.

Without `DEV_SERVER_URL`, which the script gives, the app asks the address in
`lib/app/app_config.dart`. A prod build never reads it.

## What it does

- **It answers every operation of the YAML with its example.** One just written is
  answered after a new start of the server, with no code here. A write answers with
  what was sent in place of the example's own fields.
- **It remembers only where it has code**, in `src/operations/`. An example of a
  write is not in the next list.
- **It holds both sides to the YAML.** A request that breaks it gets a `400` that
  says where. An answer of its own that breaks it is a `500`, so the app never
  learns something the YAML does not say.
- **A write sent again** gets the answer of the first, by its `id`.
- **It keeps** what it remembers in `data/dev_server.db`. Delete the file to start
  over.
- **Who is asking** is the token: `dev-` and any name. Each installed app makes a
  name for itself, unless it is given one with `--as`.
- **Its log** has nothing the user sent, and no name or token.

The control page, `http://localhost:4010/control`, makes a request slow or fail,
with the errors the YAML lists for it.

For Swagger, open `http://localhost:4010/openapi.yaml`: it is the YAML with this
server as its address. Authorize with a token such as `dev-me`.

## An operation that remembers

1. A store with its own table in `src/store/`.
2. A function under the `operationId` in a file of `src/operations/`, from
   `{ uid, params, query, body }` to the body of the answer. An error is one of
   `src/http/api_error.js`, thrown.
3. A line in `src/operations/index.js`, and the store in `src/app.js`.
4. A test in `test/`.

The sample items are the example of all four.

## Where things are

| Folder | Holds |
|---|---|
| `src/contract/` | the YAML: finding an operation, checking a request and an answer, its example |
| `src/http/` | the steps every request goes through |
| `src/operations/` | what an operation does, one file per topic |
| `src/store/` | the database |
| `src/control/` | the control page |

```bash
npm test
```

`test/app_yaml.test.js` checks the YAML itself: every operation has an example or
code, every example follows its schema, and every error is in the table.
