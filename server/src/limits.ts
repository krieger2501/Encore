/** Allows a number of calls per period and key. Kept in memory, because one server is enough for this. */
export class Limit {
  readonly #calls = new Map<string, { count: number; until: number }>();
  readonly #most: number;
  readonly #period: number;

  constructor(most: number, seconds: number) {
    this.#most = most;
    this.#period = seconds * 1000;
  }

  allows(key: string, now = Date.now()): boolean {
    if (this.#calls.size > 10_000) this.#forget(now);
    const entry = this.#calls.get(key);
    if (!entry || entry.until <= now) {
      this.#calls.set(key, { count: 1, until: now + this.#period });
      return true;
    }
    entry.count += 1;
    return entry.count <= this.#most;
  }

  #forget(now: number) {
    for (const [key, entry] of this.#calls) if (entry.until <= now) this.#calls.delete(key);
  }
}
