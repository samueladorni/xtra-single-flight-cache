//
//  Entities.swift
//  StorageDomain
//
//  Created by Samuel Adorni on 27/11/2026.
//

public struct MediaItem: Identifiable, Hashable, Sendable {
    public enum Kind: Sendable {
        case photo
        case video
    }

    public let id: String
    public let title: String
    public let kind: Kind

    public init(id: String, title: String, kind: Kind) {
        self.id = id
        self.title = title
        self.kind = kind
    }
}

public struct TotalSize: Equatable, Sendable {
    public var bytes: Int64
    public var counted: Int
    public var failed: Int

    public init(bytes: Int64 = 0, counted: Int = 0, failed: Int = 0) {
        self.bytes = bytes
        self.counted = counted
        self.failed = failed
    }

    mutating func add(_ size: Int64) {
        bytes += size
        counted += 1
    }
}

public enum MediaError: Error, Equatable, Sendable {
    case notFound(MediaItem.ID)
}
