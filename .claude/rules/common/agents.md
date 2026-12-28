# Agent Orchestration

## Available Agents

Located in `.claude/agents/` (project-local):

| Agent | Purpose | When to Use |
|-------|---------|-------------|
| planner | Implementation planning | Complex features, refactoring |
| code-explorer | Deep codebase / architecture analysis | Understand an existing feature before changing it |
| tdd-guide | Unit tests for cubits / repositories / utils | ONLY when the user asks for tests |
| code-reviewer | General code review (quality, maintainability) | After writing or modifying code |
| flutter-reviewer | Flutter/Dart review: widgets, state mgmt, idioms, performance, accessibility, clean architecture | After Flutter/Dart code changes |
| security-reviewer | Security vulnerability detection & remediation | Before commits; auth, input, storage, network |
| silent-failure-hunter | Detect swallowed errors & silent failures | After Future/Stream/network/platform-channel code |
| dart-build-resolver | Fix `dart analyze`, Flutter build & pub errors | When build or analyze fails |
| performance-optimizer | Flutter/Dart performance (jank, startup, rebuilds, memory, bundle size) | Jank, slow startup, large APK/IPA |
| refactor-cleaner | Dead code cleanup & consolidation | Code maintenance |
| doc-updater | Documentation (README, CLAUDE.md, dartdoc, architecture) | After feature / dependency / architecture changes |

## When an agent runs

Only when the user asks for it, by name or by its slash command
(`/flutter-review`, `/flutter-build`, `/flutter-test`). No agent runs on its
own after an edit: not a reviewer, not the planner, not **tdd-guide**. The
"When to Use" column says what each agent is for, not when to start it.

When the user asks for several independent agents, start them in one message
so they run at the same time.
