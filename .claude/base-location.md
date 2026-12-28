# Where the base template is (`BASE`)

The one place that says how a command finds the base. Commands and the
`flutter-standards` skill write `BASE` or `$FLUTTER_BASE_DIR` and point here.

Resolve `BASE` in this order:

1. **This repo is the base** when `pubspec.yaml` has `name: base_app` and
   `tool/rename_app.dart` exists. Then `BASE` is the repo root.
2. Otherwise `BASE` is the folder in the environment variable
   `FLUTTER_BASE_DIR`. It must hold `pubspec.yaml` and `tool/rename_app.dart`.
3. If the variable is not set, or the folder is not the base: STOP and ask the
   user for the path. Do not guess one, and do not search the disk.

Set the variable one time on each machine, in `~/.claude/settings.json`:

```json
{ "env": { "FLUTTER_BASE_DIR": "/absolute/path/to/base" } }
```

On Windows use forward slashes (`C:/Users/<name>/Repos/base`), so Git Bash and
PowerShell read the same value.
