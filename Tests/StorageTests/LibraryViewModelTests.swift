//
//  LibraryViewModelTests.swift
//  StorageTests
//
//  Created by Samuel Adorni on 27/11/2026.
//

import Testing
@testable import StorageData
import StorageDomain
@testable import StoragePresentation

@MainActor
struct LibraryViewModelTests {
    private let items = Fixtures.items(12)

    private func makeViewModel(repository: FakeSizeRepository = FakeSizeRepository()) -> LibraryViewModel {
        LibraryViewModel(library: FakeLibrary(stored: items), sizes: repository)
    }

    @Test
    func loadsTheLibrary() async {
        let viewModel = makeViewModel()

        await viewModel.load()

        #expect(viewModel.phase == .loaded)
        #expect(viewModel.items == items)
    }

    @Test
    func aRowShowsItsSizeOnceLoaded() async {
        let viewModel = makeViewModel()
        await viewModel.load()

        await viewModel.rowAppeared(items[0])

        #expect(viewModel.rowSizes == [items[0].id: 100])
    }

    @Test
    func aRowReusesACachedSizeWithoutLoading() async {
        let repository = FakeSizeRepository(cached: [items[0].id: 900])
        let viewModel = makeViewModel(repository: repository)
        await viewModel.load()

        await viewModel.rowAppeared(items[0])

        #expect(viewModel.rowSizes[items[0].id] == 900)
        #expect(repository.meter.snapshot.loads == 0)
    }

    @Test
    func computesTheTotalWithTheChosenWindow() async {
        let repository = FakeSizeRepository()
        let viewModel = makeViewModel(repository: repository)
        await viewModel.load()
        viewModel.maxConcurrentLoads = 2

        viewModel.computeTotal()
        #expect(viewModel.isComputingTotal)
        await viewModel.totalTask?.value

        #expect(viewModel.total == TotalSize(bytes: 1_200, counted: 12))
        #expect(!viewModel.isComputingTotal)
        #expect(repository.meter.snapshot.peakInFlight <= 2)
    }

    @Test
    func clearingTheCacheForgetsEverySize() async {
        let repository = FakeSizeRepository()
        let viewModel = makeViewModel(repository: repository)
        await viewModel.load()
        await viewModel.rowAppeared(items[0])
        viewModel.computeTotal()
        await viewModel.totalTask?.value

        viewModel.clearCache()

        #expect(viewModel.rowSizes.isEmpty)
        #expect(viewModel.total == nil)
        #expect(repository.cachedSize(of: items[0].id) == nil)
    }
}
