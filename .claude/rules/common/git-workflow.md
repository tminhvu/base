# Git Workflow

## Commit only when told

Never `git add` / `git commit` / `git push` on your own. After editing, report
what changed and stop. "Looks good" / "nice" / "now do X" is NOT a commit
instruction — wait for an explicit "commit" / "push". During rapid design
iteration: one commit at the end, not one per tweak.

## Commit Message Format

Conventional Commits, **English only**, with a Claude co-author trailer:

```
<type>(<scope>): <imperative summary>

<body: why it changed, what changed, impact>

Co-Authored-By: Claude <model> <noreply@anthropic.com>
```

- Types: `feat`, `fix`, `refactor`, `perf`, `chore`, `docs`, `test`, `style`,
  `build`, `ci`.
- Scope = feature / area (`onboarding`, `iap`, `rc`, `deps`, `fcm`…).
- Summary in the imperative mood, lower-case, no trailing period, ≤ 72 chars.
- Wrap identifiers in backticks.
- Body explains the WHY (root cause, trade-off), not a file list.

Examples:

```
fix(iap): correct monthly plan fallback duration from 7 to 30 days

`productDurations` is the entitlement fallback when receipt parsing fails.
Monthly was set to 7 days, so monthly subscribers were treated as expired
after one week.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>
```

```
feat(rc): add default for `proxy_server_key`
```

## Pull Request Workflow

When asked to create a PR:
1. Analyze the full commit history of the branch (not just the latest commit)
2. `git diff [base-branch]...HEAD` to see all changes
3. Summary + test plan, in English
4. Push with `-u` if the branch is new

> For the development process before git operations, see
> [development-workflow.md](./development-workflow.md).
