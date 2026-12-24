/**
 * Groups images, given which pairs are similar. Each group starts from the first
 * image that isn't in one yet, and every other image in it is similar to that
 * image. Without that rule, a chain of similar images could end up grouping two
 * that look nothing alike. Put the best images first.
 */
export function groupImages(
    ids: string[],
    pairs: [string, string][],
): string[][] {
    const similar = new Map(ids.map((id) => [id, new Set<string>()]));
    for (const [a, b] of pairs) {
        similar.get(a)?.add(b);
        similar.get(b)?.add(a);
    }

    const left = new Set(ids);
    const groups: string[][] = [];
    for (const id of ids) {
        if (!left.has(id)) continue;

        const matches = [...similar.get(id)!].filter((m) => left.has(m));
        if (matches.length === 0) continue;

        const members = new Set([id, ...matches]);
        for (const member of members) left.delete(member);
        groups.push([...members]);
    }
    return groups;
}
