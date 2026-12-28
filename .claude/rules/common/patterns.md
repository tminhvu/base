# Common Patterns

## Design Patterns

### Repository Pattern

Encapsulate data access behind a consistent interface:
- Define standard operations: findAll, findById, create, update, delete
- Concrete implementations handle storage details (database, API, file, etc.)
- Business logic depends on the abstract interface, not the storage mechanism
- Enables easy swapping of data sources and simplifies testing with mocks

### Result / Error Handling Pattern

Wrap fallible operations (repositories, use cases) in an explicit result type
instead of throwing across layers:
- Use the sealed `Result<T>` (`Ok` / `Err`) in `lib/core/exceptions/result.dart` — no `Either` / fpdart
- Carry a typed domain failure, not a raw `Exception`, so the UI can branch on it
- Map data-source exceptions to domain failures at the repository boundary
- For paginated data, return the next-page cursor/token inside the success value
