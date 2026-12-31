---
name: flutter-standards
description: |
  OPT-IN: start a NEW Flutter app from the team base template, or bring an
  EXISTING Flutter app onto it. The base (the folder in $FLUTTER_BASE_DIR) is a
  UI-free foundation: Cubit + get_it + auto_route + freezed + Result/Failure +
  dio/retrofit + drift/SharedPreferences + Firebase + flavors + strict lints +
  the shared Claude Code config.

  STRICT INVOCATION RULES — read before considering this skill:
  1. NEVER invoke proactively or "just because" the project is Flutter.
  2. ONLY invoke when the user EXPLICITLY:
     - types `/setup-flutter-standards`, or
     - asks by name: "apply flutter-standards", "start from the base",
       "use the base template", or equivalent, or
     - asks to compare their project against the base.
  3. If `.claude/standards.optout` exists in the target project, or memory
     records a decline, DO NOT propose it again unless explicitly asked.
  4. When unsure, ASK: "Do you want me to set this up from the base template?"
---

# Flutter Standards = the Base Template

The standard is no longer a folder of snippets — it is a real, runnable repo:

```
BASE = $FLUTTER_BASE_DIR      (how it is found: .claude/base-location.md)
```

Everything the standard means lives there and is the single source of truth:

| What | Where in BASE |
|---|---|
| Architecture + stack rules | `CLAUDE.md`, `.claude/rules/dart/patterns.md` |
| Boot order, error handlers, Firebase gating | `lib/app/app_config.dart`, `lib/main_{dev,prod}.dart` |
| DI | `lib/app/di/di.dart` |
| Routing | `lib/app/navigation/` (auto_route) |
| Errors | `lib/core/exceptions/` (`Result`, `Failure`, `failure_logger`) |
| Networking | `lib/data/sources/dio_factory.dart`, `base_api.dart`, `lib/data/repositories/repository.dart` |
| The app and its backend | `api.openapi.yaml`, `tool/dev_server/`, `tool/contract/`, `lib/data/contract/` |
| Storage | `lib/data/sources/local_data_source.dart`, `lib/data/sources/database/` |
| Firebase services | `lib/core/remote_config/`, `lib/data/services/fcm_service.dart` |
| Notifications / connectivity | `lib/data/services/local_notification_service.dart`, `lib/core/connectivity/` |
| State base classes | `lib/features/cubit/`, `lib/features/common/bloc/` |
| Flavors (native) | `android/app/build.gradle.kts`, `ios/Flutter/*-{dev,prod}.xcconfig`, `ios/Runner.xcodeproj`, `ios/Podfile`, `ios/scripts/` |
| Claude config | `.claude/`, `CLAUDE.md`, `.mcp.json` |
| Rename tool | `tool/rename_app.dart` |

**Always read from BASE at apply time** — never from memory of what it used
to contain. If BASE cannot be found on this machine, STOP and tell the user
(`.claude/base-location.md` says how to set it).

## Pre-flight (MUST run before any write)

1. Check `.claude/standards.optout` in the target → abort if present.
2. Check memory for a prior decline → mention it.
3. Confirm BASE exists (`BASE/pubspec.yaml`, `BASE/tool/rename_app.dart`).
4. Decide the mode:
   - **New app** — target folder is empty / doesn't exist, or the user says
     "new app".
   - **Adopt** — target is an existing Flutter project.
5. Show the plan (below), get an explicit yes.
6. Save the outcome to memory afterwards.

Then follow `/setup-flutter-standards` (`.claude/commands/setup-flutter-standards.md`)
for the exact steps.

## Mode A — New app (preferred)

Copy BASE (without its `.git`, build outputs and generated files), run
`tool/rename_app.dart`, codegen, analyze, test. The result is identical to
BASE with new identities — no merging, nothing to drift.

## Mode B — Adopt into an existing app

Port BASE's infrastructure into the project, one layer at a time, MERGING —
never overwriting app code. Conflicts with an existing different stack
(Riverpod, Provider, GetX, go_router, injectable, fpdart) → STOP and ask
whether to migrate. This is a refactor: propose per layer, get a go-ahead per
layer.

## Opt out permanently for a project

```bash
mkdir -p .claude && touch .claude/standards.optout
```

## Related

- Command: `/setup-flutter-standards`
- Ads (not part of the base yet): `/add-ads` (`.claude/templates/ads/`)
