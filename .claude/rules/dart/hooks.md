---
paths:
  - "**/*.dart"
  - "**/pubspec.yaml"
  - "**/analysis_options.yaml"
---
# Dart/Flutter Hooks

## PostToolUse Hooks

Configured in the project's `.claude/settings.json` (committed):

- **format-dart.sh** (enabled): `dart format` on the `.dart` file just
  written/edited — only that file, never the whole tree.
- **analyze-dart.sh** (disabled by default): `flutter analyze` on the edited
  file, surfaced back to Claude. Slow on large projects — enable per machine in
  `.claude/settings.local.json` if wanted:

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Write|Edit|MultiEdit",
        "hooks": [
          { "type": "command", "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/analyze-dart.sh\"" }
        ]
      }
    ]
  }
}
```

## Checks before a commit or a push

There is no CI, so these run locally:

```bash
dart format --output=none --set-exit-if-changed lib test tool
dart analyze
flutter test
```

## Useful One-liners

```bash
# Regenerate code-gen files
dart run build_runner build --delete-conflicting-outputs

# Check for outdated packages
flutter pub outdated

# Upgrade packages within constraints
flutter pub upgrade
```
