# `.claude/` — Claude Code config

Committed with the repo so every clone (any machine, any teammate) gets the
same Claude Code setup: rules, agents, slash commands, hooks, permissions,
aligned with this template's stack.

Machine-local overrides go in `.claude/settings.local.json` (gitignored).
Personal cross-project preferences go in `~/.claude/CLAUDE.md`.

## Layout

```
.claude/
├── README.md              ← this file
├── settings.json          ← permissions allow/deny + format hook (committed)
├── agents/                ← subagents
│   ├── planner.md                  Implementation planning (opus)
│   ├── code-explorer.md            Trace flows, map architecture
│   ├── code-reviewer.md            General code review
│   ├── flutter-reviewer.md         Flutter/Dart review against this stack
│   ├── security-reviewer.md        OWASP Mobile Top 10 scan
│   ├── silent-failure-hunter.md    Swallowed errors, Result/Failure gaps
│   ├── dart-build-resolver.md      Analyzer / build / pub fixes
│   ├── performance-optimizer.md    Jank, rebuilds, bundle, startup
│   ├── refactor-cleaner.md         Dead-code + duplicate cleanup
│   ├── tdd-guide.md                Unit tests — ONLY when asked
│   └── doc-updater.md              README / CLAUDE.md / dartdoc
├── commands/              ← slash commands
│   ├── flutter-build.md            /flutter-build  → dart-build-resolver
│   ├── flutter-test.md             /flutter-test   → run + fix unit tests
│   ├── flutter-review.md           /flutter-review → flutter-reviewer
│   ├── changelog.md                /changelog      → update/backfill CHANGELOG.md
│   ├── setup-flutter-standards.md  /setup-flutter-standards (new app / adopt, from the base)
│   ├── setup-firebase.md           /setup-firebase (port the base's Firebase wiring)
│   ├── setup-database-drift.md     /setup-database-drift (port the base's drift layer)
│   └── add-ads.md                  /add-ads
├── skills/
│   └── flutter-standards/          opt-in: points at the base template (see SKILL.md)
├── base-location.md       ← how a command finds the base on this machine
├── templates/
│   ├── ads/                        AdMob kit used by /add-ads
│   └── flutter-standards/          extras the base does not ship (see its README)
├── rules/                 ← auto-loaded rules
│   ├── common/            language-agnostic (workflow, git, testing policy…)
│   └── dart/              Dart/Flutter (stack patterns, style, security…)
└── hooks/
    ├── format-dart.sh     dart format on the edited .dart file (enabled)
    └── analyze-dart.sh    dart analyze on the edited file (opt-in, see rules/dart/hooks.md)
```

Plus at the repo root: `CLAUDE.md` (always loaded) and `.mcp.json` (Dart MCP
server).

## House rules encoded here

- Stack is fixed: Cubit + get_it + auto_route + freezed + Result/Failure +
  drift / SharedPreferences + Firebase (`rules/dart/patterns.md`).
- Every test that needs no screen is written with the change; no test renders
  a widget or needs a device (`rules/*/testing.md`).
- Propose → wait for go-ahead → edit → stop. Never auto-commit
  (`rules/common/development-workflow.md`, `git-workflow.md`).
- Commits: Conventional Commits in English + Claude co-author trailer.
- No unprompted `flutter build`.

## Hooks on a new machine

`format-dart.sh` needs `bash` + `dart` on PATH (Git Bash on Windows). `jq` is
optional — the hooks fall back to a grep-based parser without it.

## Notes

- `flutter-standards` (skill + `/setup-flutter-standards`) points at this repo
  on disk as the single source of truth; `base-location.md` says how a
  command finds it on each machine (`FLUTTER_BASE_DIR`). A new app is a copy
  of the base + `tool/rename_app.dart`; an existing app adopts the base layer
  by layer.
- `templates/flutter-standards/` holds only what the base does not ship (UI
  widgets, small helpers, Gradle merge snippets). It has no copy of a base
  file: those are read from the base itself.
- The `/add-ads` command uses the kit in `templates/ads/`; ads are not part
  of the base code yet.
