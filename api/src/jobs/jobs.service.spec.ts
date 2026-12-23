import { Logger } from '@nestjs/common';
import { mkdir, mkdtemp, readdir, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { In } from 'typeorm';
import { JobsService } from './jobs.service';

jest.mock(
    'src/media-item/entities/media-item.entity',
    () => ({ MediaItem: class {} }),
    { virtual: true },
);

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

        it('does not throw when the upload directory is missing', async () => {
            setRecords(names(10));
            await rm(uploadDirectory, { recursive: true });

            expect(await service.cleanupOrphanedFiles()).toEqual({ count: 0 });
        });
    });
});
