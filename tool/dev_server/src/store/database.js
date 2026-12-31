// What the server keeps between two starts. Each store makes its own tables,
// and every row belongs to a user (`uid`), so one never sees another's.

import { DatabaseSync } from 'node:sqlite';

/// `path` is a file, or `:memory:`.
export const openDatabase = (path) => new DatabaseSync(path);
