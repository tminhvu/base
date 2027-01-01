---
description: Create or update CHANGELOG.md in the uniform release format (new release or backfill from git history)
---

# Changelog (`/changelog`)

Maintain `CHANGELOG.md` at the repository root in the project's uniform release format.

## Format

Each release entry (newest first, separated by `---`):

```markdown
## [versionName+versionCode] - YYYY-MM-DD
**Commit:** `<short-hash>`

### Added
- **Feature name:** short user-facing summary of what shipped.

### Changed
- Notable behavior, UX, or performance changes.

### Fixed
- Bug fixes (optionally cite commit hash like `(`854c862`)` when grouping multiple commits).

### Store Release Notes
```xml
<en-US>
• Concise user-facing bullet(s).
</en-US>
<vi>
• Mô tả ngắn gọn dành cho người dùng.
</vi>
```
```

### Rules
- Include **only** the sections (`### Added`, `### Changed`, `### Fixed`) that apply to that release.
- Include `### Store Release Notes` on the **latest** release only (omit from older backfilled entries).
- **Character limit:** the text inside `<en-US>…</en-US>` and inside `<vi>…</vi>` MUST each be **strictly under 500 characters** (Google Play "What's new" limit). Count characters before finalizing and tighten wording if needed.
- Write Store Release Notes for end users (no internal class names, refactors, or test-only changes).

## Workflow

1. **Determine mode:**
   - **New release** (default when `CHANGELOG.md` already has entries):
     - Read `version:` from `pubspec.yaml` (`versionName+versionCode`).
     - Read the previous release's commit hash from the top entry of `CHANGELOG.md`.
     - Inspect `git log <prev-hash>..HEAD --oneline` and the relevant diffs.
     - Draft the new entry using today's date (`YYYY-MM-DD`) and `git rev-parse --short HEAD`.
   - **Backfill** (when `CHANGELOG.md` has no release entries yet, or the user asks to backfill):
     - Find past releases by tracing `pubspec.yaml` `version:` changes (`git log -p -S "version:" -- pubspec.yaml`) and/or git tags.
     - Group commits between each release boundary, newest first.
     - Add `### Store Release Notes` (`<en-US>` and `<vi>`, each < 500 chars) for the latest release only.
2. **Propose first:** show the drafted entry (or summary + character counts for `<en-US>` and `<vi>`) and wait for confirmation before writing `CHANGELOG.md`, per `CLAUDE.md`.
3. **Update `CHANGELOG.md`** and stop — never auto-commit.
