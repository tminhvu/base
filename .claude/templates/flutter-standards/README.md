# Flutter Standards — extras the base does not ship

The standard is the base repo itself (`.claude/base-location.md` says where it
is). This folder has **no copy of a base file**: boot, DI, routing, errors,
networking, storage, Firebase, lints and the native flavor setup are read
from the base, so they cannot differ from it.

What is here is what the UI-free base leaves out. Copy a file into an app
only when the app needs it.

| Here | What |
|----|----|
| `lib/features/widgets/` | Shared UI: app bar, anti-spam button, snackbar, dialogs, animation widgets |
| `lib/features/sample/` | A counter page with its cubit and state: how a page is wired to `BaseCubit` |
| `lib/core/shared/utils/` | Date/time helper, text input formatters, snackbar and style helpers |
| `lib/core/constants/size_globals.dart` | Size constants |
| `lib/gen/*.gen.dart` | Placeholder stubs, overwritten by build_runner |
| `assets/colors/colors.xml` | Color source for flutter_gen |
| `android_*.snippet` | Lines to MERGE into an existing app's Gradle files (adopt mode) |

These files are older than the base. Before you copy one, check it against
the base's rules (`CLAUDE.md`, `.claude/rules/dart/patterns.md`): errors as
`Result` / `Failure`, text through l10n, colors and text styles from the theme.

## Opt out

Create `<project_root>/.claude/standards.optout` — the skill and
`/setup-flutter-standards` both refuse to apply while it exists.
