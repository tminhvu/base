# Security Guidelines

## Mandatory Security Checks

Before ANY commit:
- [ ] No hardcoded secrets (API keys, passwords, tokens) — client-bundled values are extractable
- [ ] All external input validated (API responses, deep links, file content, user input)
- [ ] Injection-safe data access (parameterized queries for local SQLite via sqflite/drift)
- [ ] Authentication / authorization verified
- [ ] Tokens & sensitive data in secure storage (`flutter_secure_storage`), never `SharedPreferences`
- [ ] Transport security: HTTPS/TLS only; certificate pinning for sensitive APIs
- [ ] Error / log messages don't leak sensitive data (no tokens or PII in logs)

> For the full Flutter/mobile checklist (WebView, platform channels, OWASP
> Mobile Top 10), see [../dart/security.md](../dart/security.md).

## Secret Management

- NEVER hardcode secrets in source code
- ALWAYS use environment variables or a secret manager
- Validate that required secrets are present at startup
- Rotate any secrets that may have been exposed

## Security Response Protocol

If security issue found:
1. STOP immediately
2. Tell the user; run the **security-reviewer** agent if they ask for it
3. Fix CRITICAL issues before continuing
4. Rotate any exposed secrets
5. Review entire codebase for similar issues
