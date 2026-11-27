//
//  LibraryViewModel.swift
//  StoragePresentation
//
//  Created by Samuel Adorni on 27/11/2026.
//

import Foundation
import Observation
import StorageDomain

@Observable
public final class LibraryViewModel {
    nonisolated public enum Phase: Equatable, Sendable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    public private(set) var phase: Phase = .idle
    public private(set) var items: [MediaItem] = []
    public private(set) var rowSizes: [MediaItem.ID: Int64] = [:]
    public private(set) var total: TotalSize?
    public private(set) var isComputingTotal = false
    public var maxConcurrentLoads = 4

    @ObservationIgnored private let library: any MediaLibraryRepository
    @ObservationIgnored private let sizes: any MediaSizeRepository
    @ObservationIgnored private let totalSize: ComputeTotalSizeUseCase
    @ObservationIgnored private(set) var totalTask: Task<Void, Never>?

    public init(library: any MediaLibraryRepository, sizes: any MediaSizeRepository) {
        self.library = library
        self.sizes = sizes
        self.totalSize = ComputeTotalSizeUseCase(sizes: sizes)
    }

    public func load() async {
        guard phase != .loading else { return }
        phase = .loading
        do {
            items = try await library.items()
            phase = .loaded
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    /// Rows ask for their own size while the total may be loading the same items:
    /// the repository makes sure each item is read once.
    public func rowAppeared(_ item: MediaItem) async {
        guard rowSizes[item.id] == nil else { return }
        if let cached = sizes.cachedSize(of: item.id) {
            rowSizes[item.id] = cached
            return
        }
        guard let bytes = try? await sizes.size(of: item) else { return }
        rowSizes[item.id] = bytes
    }

    public func computeTotal() {
        totalTask?.cancel()
        total = nil
        isComputingTotal = true
        let items = items
        let width = maxConcurrentLoads
        totalTask = Task { [weak self, totalSize] in
            let result = await totalSize(items, maxConcurrent: width)
            guard let self, !Task.isCancelled else { return }
            total = result
            isComputingTotal = false
        }
    }

    public func cancelTotal() {
        totalTask?.cancel()
        totalTask = nil
        isComputingTotal = false
    }

    public func clearCache() {
        cancelTotal()
        sizes.invalidateAll()
        rowSizes = [:]
        total = nil
    }
}
