---
paths:
  - "api.openapi.yaml"
  - "tool/dev_server/**"
  - "tool/contract/**"
  - "lib/data/contract/**"
  - "lib/data/sources/base_api.dart"
---
# The app and its backend

`api.openapi.yaml` is the single source of truth between the app and its backend.

## The YAML

- **A change goes there first**, before the app's code, and raises `info.version`:
  the last number for words, the middle one for something added.
- **It says what the app sends and gets back**, and nothing of how the backend
  does it. It is evergreen: no "not built yet", no dates, no history.
- **It is the whole message to the backend developer.** What was decided
  elsewhere is not decided until it is there.
- **Changes only add** once a build is on phones: nothing goes away or changes its
  meaning, and nothing new is required in a request.
- Every operation has an `operationId`, an example of its answer, and only errors
  of the table under "Errors". `npm test` in `tool/dev_server` checks all three.
- A schema uses only the rules `ContractChecker` knows. `tool/contract/build.dart`
  names one it does not.
- After a change: `dart run tool/contract/build.dart`, or a test fails.

## The app's side

- One method of `BaseApi` per operation, with the same path.
- **The app makes the id** of what the user makes (`newRecordId`) and keeps it for
  the retry, so a request sent twice counts once (`AddSampleItemCubit`).
- **A time is an `OffsetTime`**: it keeps the user's own day.
- A list is read a page at a time (`loadMore`), never all of it in a loop.
- An error is told apart by `Failure.errorCode`, the `code` of the YAML.

## The dev server

- An operation without code answers with its example. Write code for it
  (`src/operations/`) only when the app has to see what it did before.
- It is a testing tool, no model for the backend.
