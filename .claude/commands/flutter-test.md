---
description: Run the Flutter unit test suite, report failures, and incrementally fix them. Unit tests only — this project has no widget, golden or integration tests.
---

# Flutter Test

Runs `flutter test` and fixes failures one at a time.

Project policy (see `.claude/rules/dart/testing.md`): **no UI tests**, and
**no new tests unless the user asked**. This command runs and repairs the
tests that exist; it does not add coverage on its own.

## What This Command Does

1. **Run Tests**: `flutter test` (or the file(s) the user named)
2. **Parse Failures**: identify each failing test and its cause
3. **Fix Incrementally**: fix the implementation (or the test, if the test is
   wrong — say which), one failure at a time
4. **Verify**: re-run after each fix
5. **Report**: passing / failing counts and anything left

## Commands Run

```bash
# All tests
flutter test 2>&1

# One file
flutter test test/unit/data/repositories/base_repository_test.dart 2>&1

# Name filter
flutter test --name "maps 401" 2>&1
```

## Common Failures

| Failure | Typical Fix |
|---------|-------------|
| `Expected: <X> Actual: <Y>` | Fix implementation, or the assertion if the behavior change was intended |
| `type 'Null' is not a subtype` in a mock | Missing `when(...)` stub, or `registerFallbackValue` for a custom arg type |
| `Bad state: Cannot emit new states after calling close` | Cubit closed in `tearDown` before the awaited call finished — `await` the action |
| `LateInitializationError` | Initialize `late` fields in `setUp()` |
| Generated file missing (`*.g.dart`) | `dart run build_runner build --delete-conflicting-outputs` |

## Related

- `/flutter-build` — fix analyzer / build errors first
- Agent: `tdd-guide` — write unit tests (only on request)
