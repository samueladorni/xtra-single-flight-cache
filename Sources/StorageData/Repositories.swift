//
//  Repositories.swift
//  StorageData
//
//  Created by Samuel Adorni on 27/11/2026.
//

import StorageDomain

public final class CachedMediaSizeRepository: MediaSizeRepository {
    private let source: any MediaSizeDataSource
    private let cache = SingleFlightCache<MediaItem.ID, Int64>()
    private let meter: LoadMeter?

    public init(source: any MediaSizeDataSource, meter: LoadMeter? = nil) {
        self.source = source
        self.meter = meter
    }

    public func cachedSize(of id: MediaItem.ID) -> Int64? {
        cache.peek(id)
    }

    public func size(of item: MediaItem) async throws -> Int64 {
        meter?.recordRequest()
        let id = item.id
        return try await cache.value(for: id) { [source] in
            try await source.fileSize(of: id)
        }
    }

    public func invalidateAll() {
        cache.removeAll()
    }
}

public struct SimulatedMediaLibrary: MediaLibraryRepository {
    private let count: Int

    public init(count: Int = 600) {
        self.count = count
    }

    public func items() async throws -> [MediaItem] {
        (1...max(1, count)).map { index in
            let isVideo = index.isMultiple(of: 7)
            let number = String(index)
            let id = (isVideo ? "MOV_" : "IMG_") + String(repeating: "0", count: max(0, 4 - number.count)) + number
            return MediaItem(id: id, title: id, kind: isVideo ? .video : .photo)
        }
    }
}
