import { Injectable } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { readdir, stat } from 'node:fs/promises';
import { join } from 'node:path';

/** How many files to look at at the same time. */
const CONCURRENCY = 32;

interface Measured {
    modified: number;
    size: number;
}

/** Measures the files that are made from media: thumbnails and HLS streams. */
@Injectable()
export class GeneratedFilesService {
    /**
     * The sizes of streams by media item ID. Long videos have hundreds of files,
     * which would be slow to look at every time.
     */
    private streams = new Map<string, Measured>();

    constructor(private readonly configService: ConfigService) {}

    /** Returns the size of the files for each media item ID, in bytes. */
    async sizes(): Promise<Map<string, number>> {
        const directory = this.configService.get<string>('UPLOAD_DIRECTORY')!;
        const sizes = new Map<string, number>();
        const add = (id: string, size: number) =>
            sizes.set(id, (sizes.get(id) ?? 0) + size);

        const thumbnails = join(directory, 'thumbnails');
        await forEachEntry(thumbnails, async (name) => {
            const { size } = await stat(join(thumbnails, name));
            add(name.split('.')[0], size);
        });

        const hls = join(directory, 'hls');
        const streams = new Map<string, Measured>();
        await forEachEntry(hls, async (id) => {
            const stream = await this.measureStream(join(hls, id), id);
            streams.set(id, stream);
            add(id, stream.size);
        });
        this.streams = streams;

        return sizes;
    }

    private async measureStream(path: string, id: string): Promise<Measured> {
        // Changes whenever a file is added to the directory.
        const { mtimeMs: modified } = await stat(path);
        const known = this.streams.get(id);
        if (known?.modified === modified) return known;

        let size = 0;
        for (const name of await readdir(path)) {
            size += (await stat(join(path, name))).size;
        }
        return { modified, size };
    }
}

/** Skips entries that fail, as they can be deleted in the meantime. */
async function forEachEntry(
    directory: string,
    action: (name: string) => Promise<void>,
) {
    const names = await readdir(directory).catch(() => [] as string[]);
    const work = async () => {
        for (let name = names.pop(); name; name = names.pop()) {
            await action(name).catch(() => null);
        }
    };
    await Promise.all(Array.from({ length: CONCURRENCY }, work));
}
