//
//  Repositories.swift
//  StorageDomain
//
//  Created by Samuel Adorni on 27/11/2026.
//

public protocol MediaLibraryRepository: Sendable {
    func items() async throws -> [MediaItem]
}

public protocol MediaSizeRepository: Sendable {
    /// A non-blocking peek, safe to call from a view body.
    func cachedSize(of id: MediaItem.ID) -> Int64?
    func size(of item: MediaItem) async throws -> Int64
    func invalidateAll()
}
