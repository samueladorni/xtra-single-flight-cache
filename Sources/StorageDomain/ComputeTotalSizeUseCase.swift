//
//  ComputeTotalSizeUseCase.swift
//  StorageDomain
//
//  Created by Samuel Adorni on 27/11/2026.
//

public struct ComputeTotalSizeUseCase: Sendable {
    private let sizes: any MediaSizeRepository

    public init(sizes: any MediaSizeRepository) {
        self.sizes = sizes
    }

    /// Sums the size of `items`, loading at most `maxConcurrent` of them at a time.
    ///
    /// Items that fail are counted in `failed` instead of failing the whole total.
    /// When the calling task is cancelled no new loads are started and the partial total is returned.
    public func callAsFunction(_ items: [MediaItem], maxConcurrent: Int) async -> TotalSize {
        var total = TotalSize()
        var uncached: [MediaItem] = []
        for item in items {
            if let bytes = sizes.cachedSize(of: item.id) {
                total.add(bytes)
            } else {
                uncached.append(item)
            }
        }
        guard !uncached.isEmpty else { return total }

        // A sliding window instead of one child task per item: the real source blocks a thread
        // per call, and one task per asset parked hundreds of threads on large libraries.
        return await withTaskGroup(of: Int64?.self, returning: TotalSize.self) { group in
            var pending = uncached.makeIterator()
            for _ in 0..<max(1, maxConcurrent) {
                guard let item = pending.next() else { break }
                group.addTask { try? await sizes.size(of: item) }
            }
            while let bytes = await group.next() {
                if let bytes {
                    total.add(bytes)
                } else {
                    total.failed += 1
                }
                guard !Task.isCancelled else {
                    group.cancelAll()
                    break
                }
                if let item = pending.next() {
                    group.addTask { try? await sizes.size(of: item) }
                }
            }
            return total
        }
    }
}
