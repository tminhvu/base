# Development Workflow

> See [git-workflow.md](./git-workflow.md) for commits and PRs.

## 1. Propose, then code

For every task: propose the approach (and ask clarifying questions) → wait for
an explicit go-ahead → edit. Exploration (reading, searching) is fine before
approval; edits are not. This applies even when the task looks small.

## 2. Research & reuse

- Check the existing `core/` / `data/` infrastructure first — most plumbing
  (errors, Dio, storage, notifications, RC, FCM, connectivity) already exists.
- Check pub.dev before hand-rolling a utility; prefer battle-tested packages.
- Confirm version-specific API behavior against the package docs of the
  version in `pubspec.lock`.

## 3. Plan larger work

For multi-file features or refactors, write the plan in the conversation — no
separate planning documents unless asked. The **planner** agent runs only when
the user asks for it.

## 4. Implement

- Follow [dart/patterns.md](../dart/patterns.md) (Result, Cubit, get_it,
  auto_route, feature layout).
- User-facing controls (close buttons, CTAs, back navigation): trace every code
  path the change touches. A guard flag read by both a handler AND
  `onWillPop` / `PopScope` / lifecycle callbacks can self-cancel
  (`Navigator.maybePop()` goes through the pop scope, `pop()` doesn't).
- New user-facing strings go through l10n in the same change — add the key to
  every `lib/l10n/intl_*.arb`. Hard-coded copy = unfinished work.
- Tests: every test that needs no screen comes with the change — see
  [testing.md](./testing.md).

## 5. Verify

- `dart analyze` (terminal) on what you touched; `dart format` only the files
  you edited — never reformat the whole tree.
- Don't run `flutter build apk/appbundle/ipa` without asking — it takes
  minutes. Offer it.
- Reviewer agents run only when the user asks (`/flutter-review`).

## 6. Hand off

- Report what changed, then stop (no auto-commit).
- List any steps you cannot do from this machine (Xcode / macOS-only,
  App Store Connect / Play Console, Firebase Console seeding, physical-device
  checks) explicitly at the end of the turn, and leave a
  `// TODO(human): <reason>` breadcrumb in the relevant file.
