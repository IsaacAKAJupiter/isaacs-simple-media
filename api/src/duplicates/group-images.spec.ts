import { groupImages } from './group-images';
import { HashIndex, MAX_HASH_DISTANCE } from './hash-index';

describe('groupImages', () => {
    it('only groups images that are similar to the first one', () => {
        const groups = groupImages(
            ['a', 'b', 'c', 'd', 'e', 'f'],
            [
                ['b', 'a'],
                ['b', 'c'],
                ['c', 'd'],
                ['a', 'e'],
                ['f', 'unknown'],
            ],
        );
        expect(groups).toEqual([
            ['a', 'b', 'e'],
            ['c', 'd'],
        ]);
    });
});

describe('HashIndex', () => {
    it('finds hashes with few enough different bits', () => {
        const hash = Buffer.from('0123456789abcdef', 'hex');
        const flip = (count: number, step: number) => {
            const result = Buffer.from(hash);
            for (let i = 0; i < count; i++) {
                const bit = 63 - i * step;
                result[bit >> 3] ^= 1 << (bit & 7);
            }
            return result;
        };

        const index = new HashIndex();
        index.add('same', hash);
        index.add('close', flip(MAX_HASH_DISTANCE, 1));
        index.add('spread', flip(MAX_HASH_DISTANCE, 3));
        index.add('far', flip(MAX_HASH_DISTANCE + 1, 1));
        index.add('opposite', flip(64, 1));
        expect(index.findClose(hash)).toEqual(['same', 'close', 'spread']);
    });
});
