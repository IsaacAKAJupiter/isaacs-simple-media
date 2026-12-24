import { Logger } from '@nestjs/common';
import {
    access,
    mkdir,
    mkdtemp,
    readdir,
    rm,
    writeFile,
} from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { In } from 'typeorm';
import { JobsService } from './jobs.service';

describe('JobsService', () => {
    let root: string;
    let uploadDirectory: string;
    let repository: { find: jest.Mock; delete: jest.Mock };
    let service: JobsService;

    const names = (count: number) =>
        Array.from({ length: count }, (_, i) => `item${i}`);
    const setRecords = (ids: string[]) =>
        repository.find.mockResolvedValue(
            ids.map((id) => ({ id, extension: 'jpg' })),
        );
    const writeFiles = (ids: string[]) =>
        Promise.all(
            ids.map((id) => writeFile(join(uploadDirectory, `${id}.jpg`), '')),
        );

    /** Writes everything that can be made from an item. */
    const writeRemnants = async (id: string) => {
        await mkdir(join(uploadDirectory, 'thumbnails'), { recursive: true });
        await mkdir(join(uploadDirectory, 'hls', id), { recursive: true });
        for (const path of remnants(id)) {
            await writeFile(join(uploadDirectory, path), '');
        }
    };
    const remnants = (id: string) => [
        `thumbnails/${id}.png`,
        `thumbnails/${id}.webp`,
        `hls/${id}/stream.m3u8`,
    ];
    const existingRemnants = async (id: string) => {
        const existing: string[] = [];
        for (const path of remnants(id)) {
            await access(join(uploadDirectory, path)).then(
                () => existing.push(path),
                () => null,
            );
        }
        return existing;
    };

    beforeEach(async () => {
        Logger.overrideLogger(false);
        root = await mkdtemp(join(tmpdir(), 'ism-jobs-'));
        uploadDirectory = join(root, 'upload');
        await mkdir(uploadDirectory);
        repository = { find: jest.fn(), delete: jest.fn() };
        service = new JobsService(
            repository as any,
            { get: () => uploadDirectory } as any,
        );
    });

    afterEach(() => rm(root, { recursive: true, force: true }));

    describe('cleanupOrphanedMediaItems', () => {
        it('deletes a small number of records without files', async () => {
            setRecords(names(10));
            await writeFiles(names(9));

            expect(await service.cleanupOrphanedMediaItems()).toEqual({
                count: 1,
            });
            expect(repository.delete).toHaveBeenCalledWith({
                id: In(['item9']),
            });
        });

        it('deletes the thumbnails of deleted records only', async () => {
            setRecords(names(10));
            await writeFiles(names(9));
            await writeRemnants('item8');
            await writeRemnants('item9');

            await service.cleanupOrphanedMediaItems();
            expect(await existingRemnants('item8')).toEqual(remnants('item8'));
            expect(await existingRemnants('item9')).toEqual([]);
        });

        it('deletes nothing when the upload directory is missing', async () => {
            setRecords(names(10));
            await rm(uploadDirectory, { recursive: true });

            expect(await service.cleanupOrphanedMediaItems()).toEqual({
                count: 0,
            });
            expect(repository.delete).not.toHaveBeenCalled();
        });

        it.each([0, 7])(
            'deletes nothing when only %i of 10 files exist',
            async (count) => {
                setRecords(names(10));
                await writeFiles(names(count));

                expect(await service.cleanupOrphanedMediaItems()).toEqual({
                    count: 0,
                });
                expect(repository.delete).not.toHaveBeenCalled();
            },
        );
    });

    describe('cleanupOrphanedFiles', () => {
        it('deletes a small number of files without records', async () => {
            setRecords(names(9));
            await writeFiles(names(10));

            expect(await service.cleanupOrphanedFiles()).toEqual({ count: 1 });
            expect((await readdir(uploadDirectory)).sort()).toEqual(
                names(9).map((id) => `${id}.jpg`),
            );
        });

        it.each([0, 7])(
            'deletes nothing when only %i of 10 records exist',
            async (count) => {
                setRecords(names(count));
                await writeFiles(names(10));

                expect(await service.cleanupOrphanedFiles()).toEqual({
                    count: 0,
                });
                expect(await readdir(uploadDirectory)).toHaveLength(10);
            },
        );

        it('keeps thumbnails and originals of existing items', async () => {
            setRecords(names(10));
            await writeFiles([...names(10), 'orphan']);
            await writeRemnants('item0');
            await writeRemnants('orphan');
            // Left by a GIF that became a video.
            await writeFile(join(uploadDirectory, 'item0.gif'), '');

            expect(await service.cleanupOrphanedFiles()).toEqual({ count: 1 });
            expect(await existingRemnants('item0')).toEqual(remnants('item0'));
            expect(await existingRemnants('orphan')).toEqual([]);
            expect((await readdir(uploadDirectory)).sort()).toEqual(
                [
                    'hls',
                    'item0.gif',
                    'thumbnails',
                    ...names(10).map((id) => `${id}.jpg`),
                ].sort(),
            );
        });

        it('keeps all thumbnails when deleting a dotfile', async () => {
            setRecords(names(10));
            await writeFiles(names(10));
            await writeRemnants('item0');
            await writeFile(join(uploadDirectory, '.DS_Store'), '');

            expect(await service.cleanupOrphanedFiles()).toEqual({ count: 1 });
            expect(await existingRemnants('item0')).toEqual(remnants('item0'));
        });

        it('does not throw when the upload directory is missing', async () => {
            setRecords(names(10));
            await rm(uploadDirectory, { recursive: true });

            expect(await service.cleanupOrphanedFiles()).toEqual({ count: 0 });
        });
    });

    describe('removeFileAndRemnants', () => {
        it('deletes thumbnails even if the original is gone', async () => {
            await writeRemnants('item0');
            await service.removeFileAndRemnants('item0.jpg');
            expect(await existingRemnants('item0')).toEqual([]);
        });
    });
});
