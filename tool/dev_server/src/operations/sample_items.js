// EXAMPLE: operations that remember. Delete it with the sample feature.

const PAGE_SIZE = 20;

export const sampleItemOperations = ({ sampleItems }) => ({
  listSampleItems({ uid, query }) {
    // From where the last page ended, not from its number: an item added
    // meanwhile would push one of that page onto this one.
    const found = sampleItems.newestFirst(uid, { before: query.cursor, limit: PAGE_SIZE + 1 });
    const page = found.slice(0, PAGE_SIZE);
    return {
      items: page.map(({ item }) => item),
      nextCursor: found.length > PAGE_SIZE ? String(page.at(-1).place) : null,
    };
  },

  createSampleItem({ uid, body: { id, name, createdAt } }) {
    const item = { id, name, createdAt };
    sampleItems.add(uid, item);
    return item;
  },
});
