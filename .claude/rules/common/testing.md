# Testing Requirements

## Policy

- **Every test that needs no screen is written, with the change.** A change
  that adds or changes logic comes with its tests in the same turn; the
  proposal lists them.
  - **Unit** — logic alone: models, mapping, services, cubits, helpers, tools.
  - **Integration** — where pieces meet, with real parts: the API client on a
    local HTTP server, the database in memory, a cubit on its real repository.
  - **End to end without a screen** — the real dependency graph on the fake
    backend.
  - **Contract** — a feature's fake answers must decode through its real API
    and model.
- **No test renders a widget or needs a device.** No widget, golden,
  `integration_test` or on-device E2E test: not written, not proposed, not
  requested in reviews. A UI flow is checked by driving an emulator or a
  device, when the user asks.
- Code with no logic of its own (wiring, layout) needs no test.
- Keep every test passing when touching the code it covers.
- Verification after edits = the tests + `dart analyze` + a careful diff read.
  Don't run `flutter build` to verify (slow) — offer it instead.

See [dart/testing.md](../dart/testing.md) for tools and shapes.

## Shape

- Arrange-Act-Assert structure.
- Behavior-describing names:

```dart
test('returns cached value when the network is unavailable', () {});
test('emits error when the repository fails', () {});
```

- Fix the implementation, not the test — unless the test is wrong.
