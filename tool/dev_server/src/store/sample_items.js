// EXAMPLE: a store of its own table. Delete it with the sample feature.

export class SampleItems {
  #database;

  constructor(database) {
    this.#database = database;
    database.exec(`
      CREATE TABLE IF NOT EXISTS sample_items (
        place INTEGER PRIMARY KEY AUTOINCREMENT,
        uid TEXT NOT NULL,
        id TEXT NOT NULL,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL,
        UNIQUE (uid, id)
      ) STRICT;
    `);
  }

  add(uid, { id, name, createdAt }) {
    this.#database
      .prepare('INSERT INTO sample_items (uid, id, name, created_at) VALUES (?, ?, ?, ?)')
      .run(uid, id, name, createdAt);
  }

  /// At most `limit` items added before the one at the place `before`, or the
  /// newest ones: `{ place, item }`.
  newestFirst(uid, { before = String(Number.MAX_SAFE_INTEGER), limit }) {
    return this.#database
      .prepare('SELECT place, id, name, created_at AS createdAt FROM sample_items WHERE uid = ? AND place < CAST(? AS INTEGER) ORDER BY place DESC LIMIT ?')
      .all(uid, before, limit)
      .map(({ place, ...item }) => ({ place, item }));
  }
}
