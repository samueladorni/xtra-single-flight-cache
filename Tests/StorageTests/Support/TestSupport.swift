//
//  TestSupport.swift
//  StorageTests
//
//  Created by Samuel Adorni on 27/11/2026.
//

import Synchronization
import Testing
@testable import StorageData
import StorageDomain

extension Tag {
    /// Tests that rely on real time passing.
    @Tag static var timing: Self
    /// Tests that document a concurrency pitfall rather than production code.
    @Tag static var pitfall: Self
}

final class Counter: Sendable {
    private let count = Mutex(0)

    var value: Int { count.withLock { $0 } }

    func increment() {
        count.withLock { $0 += 1 }
    }
}

/// Suspends every caller until `parties` of them have arrived.
actor Rendezvous {
    private let parties: Int
    private var arrived = 0
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(parties: Int) {
        self.parties = parties
    }

    func arrive() async {
        arrived += 1
        guard arrived < parties else {
            waiting.forEach { $0.resume() }
            waiting.removeAll()
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }
}

final class FakeSizeRepository: MediaSizeRepository {
    let meter = LoadMeter()
    private let failing: Set<MediaItem.ID>
    private let latency: Duration
    private let cached: Mutex<[MediaItem.ID: Int64]>

    init(
        cached: [MediaItem.ID: Int64] = [:],
        failing: Set<MediaItem.ID> = [],
        latency: Duration = .milliseconds(2)
    ) {
        self.cached = Mutex(cached)
        self.failing = failing
        self.latency = latency
    }

    func cachedSize(of id: MediaItem.ID) -> Int64? {
        cached.withLock { $0[id] }
    }

    func size(of item: MediaItem) async throws -> Int64 {
        meter.loadStarted()
        defer { meter.loadFinished() }
        try await Task.sleep(for: latency)
        if failing.contains(item.id) { throw MediaError.notFound(item.id) }
        cached.withLock { $0[item.id] = 100 }
        return 100
    }

    func invalidateAll() {
        cached.withLock { $0.removeAll() }
    }
}

struct FakeLibrary: MediaLibraryRepository {
    let stored: [MediaItem]

    func items() async throws -> [MediaItem] { stored }
}

enum Fixtures {
    static func items(_ count: Int) -> [MediaItem] {
        (1...count).map { MediaItem(id: "IMG_\($0)", title: "IMG_\($0)", kind: .photo) }
    }
}
