//
//  MediaSizeSources.swift
//  StorageData
//
//  Created by Samuel Adorni on 27/11/2026.
//

import Foundation
#if canImport(Photos)
import Photos
#endif
import StorageDomain

public protocol MediaSizeDataSource: Sendable {
    func fileSize(of id: MediaItem.ID) async throws -> Int64
}

/// Deterministic sizes and latencies, so the demo behaves the same on every launch.
public struct SimulatedMediaSource: MediaSizeDataSource {
    public init() {}

    public func fileSize(of id: MediaItem.ID) async throws -> Int64 {
        let seed = Self.seed(for: id)
        try await Task.sleep(for: .milliseconds(80 + Int(seed % 220)))
        let bytes = Int64(600_000 + seed % 9_000_000)
        return id.hasPrefix("MOV") ? bytes * 12 : bytes
    }

    // FNV-1a: stable across launches, unlike Hasher.
    private static func seed(for id: String) -> UInt64 {
        id.utf8.reduce(UInt64(14_695_981_039_346_656_037)) { hash, byte in
            (hash ^ UInt64(byte)) &* 1_099_511_628_211
        }
    }
}

#if canImport(Photos)
/// The source used against a real photo library.
public struct PhotoKitMediaSource: MediaSizeDataSource {
    public init() {}

    public func fileSize(of id: MediaItem.ID) async throws -> Int64 {
        try await withCheckedThrowingContinuation { continuation in
            // PHAssetResource answers synchronously and can take hundreds of milliseconds:
            // keep it off the cooperative pool and let the caller bound how many run at once.
            DispatchQueue.global(qos: .utility).async {
                guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else {
                    continuation.resume(throwing: MediaError.notFound(id))
                    return
                }
                let bytes = PHAssetResource.assetResources(for: asset)
                    .compactMap { $0.value(forKey: "fileSize") as? Int64 }
                    .reduce(0, +)
                continuation.resume(returning: bytes)
            }
        }
    }
}
#endif

/// Counts loads and how many run at the same time.
public struct MeteredMediaSource: MediaSizeDataSource {
    private let base: any MediaSizeDataSource
    private let meter: LoadMeter

    public init(_ base: any MediaSizeDataSource, meter: LoadMeter) {
        self.base = base
        self.meter = meter
    }

    public func fileSize(of id: MediaItem.ID) async throws -> Int64 {
        meter.loadStarted()
        defer { meter.loadFinished() }
        return try await base.fileSize(of: id)
    }
}
