//
//  ComputeTotalSizeTests.swift
//  StorageTests
//
//  Created by Samuel Adorni on 27/11/2026.
//

import Testing
import StorageData
import StorageDomain

struct ComputeTotalSizeTests {

    @Test(arguments: [1, 2, 4, 8])
    func neverRunsMoreLoadsThanTheWindow(width: Int) async {
        let repository = FakeSizeRepository()
        let totalSize = ComputeTotalSizeUseCase(sizes: repository)

        let total = await totalSize(Fixtures.items(40), maxConcurrent: width)

        #expect(total == TotalSize(bytes: 4_000, counted: 40))
        #expect(repository.meter.snapshot.loads == 40)
        #expect(repository.meter.snapshot.peakInFlight <= width)
    }

    @Test
    func cachedItemsAreCountedWithoutLoading() async {
        let items = Fixtures.items(20)
        let cached = Dictionary(uniqueKeysWithValues: items.prefix(10).map { ($0.id, Int64(500)) })
        let repository = FakeSizeRepository(cached: cached)

        let total = await ComputeTotalSizeUseCase(sizes: repository)(items, maxConcurrent: 4)

        #expect(total == TotalSize(bytes: 10 * 500 + 10 * 100, counted: 20))
        #expect(repository.meter.snapshot.loads == 10)
    }

    @Test
    func failedItemsAreReportedInsteadOfFailingTheTotal() async {
        let items = Fixtures.items(20)
        let repository = FakeSizeRepository(failing: ["IMG_3", "IMG_7", "IMG_19"])

        let total = await ComputeTotalSizeUseCase(sizes: repository)(items, maxConcurrent: 3)

        #expect(total == TotalSize(bytes: 17 * 100, counted: 17, failed: 3))
    }

    @Test(arguments: [0, -3])
    func aWindowBelowOneStillMakesProgress(width: Int) async {
        let total = await ComputeTotalSizeUseCase(sizes: FakeSizeRepository())(Fixtures.items(5), maxConcurrent: width)

        #expect(total.counted == 5)
    }

    @Test(.tags(.timing))
    func stopsStartingLoadsOnceCancelled() async throws {
        let repository = FakeSizeRepository(latency: .milliseconds(5))
        let totalSize = ComputeTotalSizeUseCase(sizes: repository)

        let task = Task { await totalSize(Fixtures.items(200), maxConcurrent: 1) }
        try await Task.sleep(for: .milliseconds(30))
        task.cancel()
        let total = await task.value

        #expect(total.counted + total.failed < 200)
        #expect(repository.meter.snapshot.inFlight == 0)
    }
}
