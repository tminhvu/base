// "Every write can be sent again": what a write was answered is kept, and a
// repeat gets the same. One that failed keeps nothing, so it counts as new.

export class Repeats {
  #database;
  /// The writes going on, by who and what they are of.
  #running = new Map();

  constructor(database) {
    this.#database = database;
    database.exec(`
      CREATE TABLE IF NOT EXISTS answers (
        uid TEXT NOT NULL,
        operation TEXT NOT NULL,
        id TEXT NOT NULL,
        body TEXT,
        PRIMARY KEY (uid, operation, id)
      ) STRICT;
    `);
  }

  /// The answer `id` got from `operation` before, or that of `work`. Two at the
  /// same moment count as one.
  once({ uid, operation, id }, work) {
    const key = JSON.stringify([uid, operation, id]);
    const running = this.#running.get(key);
    if (running) return running;
    const mine = this.#answer({ uid, operation, id }, work).finally(() => this.#running.delete(key));
    this.#running.set(key, mine);
    return mine;
  }

  async #answer({ uid, operation, id }, work) {
    const kept = this.#database
      .prepare('SELECT body FROM answers WHERE uid = ? AND operation = ? AND id = ?')
      .get(uid, operation, id);
    if (kept) return kept.body === null ? undefined : JSON.parse(kept.body);
    const body = await work();
    this.#database
      .prepare('INSERT INTO answers (uid, operation, id, body) VALUES (?, ?, ?, ?)')
      .run(uid, operation, id, body === undefined ? null : JSON.stringify(body));
    return body;
  }
}
